class_name InventoryScreen
extends CanvasLayer
## O inventário no jeito do Genshin: o jogo pausa e fica borrado atrás; trilho de abas à esquerda,
## "Inventory / Aba" no topo com a contagem e o fechar à direita, grade de cartões pela raridade e
## o painel do item escolhido à direita; embaixo, ordenar pela qualidade. A tecla do inventário abre
## e fecha; Esc fecha; as setas andam pela grade e Tab/Shift+Tab trocam de aba. As armas se
## equipam e desequipam pelo botão do painel, por duplo clique no cartão ou por Enter/A nele; os
## consumíveis se usam pelo botão do painel. A aba Equipment troca a grade pelos lugares do corpo
## e a soma dos status (EquipmentPanel). As moedas ficam sempre à vista no topo, ao lado da
## contagem, como o Mora no inventário do Genshin. Textos em inglês (o jogo sai primeiro em inglês).
## Three fixed zones fill the screen: the grid on the left (it scrolls), the hero with his seven
## places in the middle (HeroDoll) and the chosen item on the right, which compares a piece not worn
## with the one worn in its place. A bar at the bottom names the keys. The sort button steps through
## quality (highest, lowest), type and name. A piece that came in shows "New" until it is chosen.

const TOGGLE_ACTION: StringName = &"inventory"
const CLOSE_ACTION: StringName = &"toggle_menu"
const NEXT_TAB_ACTION: StringName = &"ui_focus_next"
## With the bag open: lock or free the chosen piece, throw one away (Inventory rules).
const LOCK_KEY: Key = KEY_F
const DROP_KEY: Key = KEY_X
const PLACES_TEXT: String = "%s %d / %d"
const PREVIOUS_TAB_ACTION: StringName = &"ui_focus_prev"
const REFERENCE_SIZE: Vector2 = Vector2(1920.0, 1080.0)
const RAIL_RECT: Rect2 = Rect2(46.0, 0.0, 100.0, 1080.0)
const RAIL_TOP: float = 150.0
const RAIL_STEP: float = 116.0
const TAB_SIZE: float = 76.0
## The left zone: the grid scrolls inside this rectangle (the margin keeps the chosen card's glow).
const GRID_RECT: Rect2 = Rect2(176.0, 120.0, 680.0, 830.0)
const GRID_MARGIN: int = 10
const GRID_COLUMNS: int = 4
const GRID_GAP: float = 16.0
const GRID_WIDTH: float = GRID_COLUMNS * ItemCard.CARD_SIZE.x + (GRID_COLUMNS - 1) * GRID_GAP
const SORT_RECT: Rect2 = Rect2(186.0, 958.0, 340.0, 52.0)
## The right zone: the chosen item.
const DETAIL_POSITION: Vector2 = Vector2(1280.0, 130.0)
## The bar of keys along the bottom.
const KEYS_RECT: Rect2 = Rect2(146.0, 1024.0, 1774.0, 56.0)
const KEYS_SIZE: int = 22
const KEYS_GAP: int = 44
## A moeda e o saldo no topo, à esquerda da contagem da aba.
const EMPTY_TEXT_BY_TAB: Dictionary[ItemCatalog.Tab, String] = {
	ItemCatalog.Tab.WEAPONS: "No weapons in your bag.",
	ItemCatalog.Tab.APPAREL:
	"Nothing to wear yet.\nThe armorer and the tailor sell clothes and armor.",
	ItemCatalog.Tab.EQUIPMENT: "",
	ItemCatalog.Tab.MATERIALS:
	"No materials yet.\nCreatures in the wild leave materials when they fall.",
	ItemCatalog.Tab.CONSUMABLES:
	"Nothing to eat or drink.\nThe village shops sell food and potions.",
}
const SORT_TEXT_BY_ORDER: Dictionary[Inventory.Order, String] = {
	Inventory.Order.RAREST_FIRST: "Sort: quality, highest first",
	Inventory.Order.COMMONEST_FIRST: "Sort: quality, lowest first",
	Inventory.Order.BY_TYPE: "Sort: type",
	Inventory.Order.BY_NAME: "Sort: name",
}
const BACKDROP_SHADER: Shader = preload("res://features/inventory/inventory_backdrop.gdshader")

@export var inventory: Inventory

var tab: ItemCatalog.Tab = ItemCatalog.Tab.WEAPONS
var chosen_item: StringName = &""
var order: Inventory.Order = Inventory.Order.RAREST_FIRST

var _root: Control = Control.new()
var _grid: GridContainer = GridContainer.new()
var _scroll: ScrollContainer = ScrollContainer.new()
var _title: Label = InventoryStyle.label("", 30, InventoryStyle.BEIGE)
var _count: Label = InventoryStyle.label("", 28, InventoryStyle.BEIGE)
## O dinheiro dela, no topo ao lado da contagem (pedido do dono).
var _coins: Label
var _empty: Label = InventoryStyle.label("", 28, Color(InventoryStyle.BEIGE, 0.8))
var _sort: Button = Button.new()
var _tab_buttons: Dictionary[ItemCatalog.Tab, Button] = {}
var _tab_symbols: Dictionary[ItemCatalog.Tab, TabSymbol] = {}
var _cards: Dictionary[StringName, ItemCard] = {}
var _icons: ItemIcons = ItemIcons.new()
var _detail: InventoryDetail = InventoryDetail.new()
var _equipment: EquipmentPanel = EquipmentPanel.new()
var _doll: HeroDoll = HeroDoll.new(_icons)
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _sounds: InventorySounds = InventorySounds.new()


func _ready() -> void:
	layer = 20
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_icons)
	add_child(_sounds)
	add_child(_root)
	_build_backdrop()
	_build_rail()
	_build_top()
	_build_grid()
	_build_empty_text()
	_build_sort()
	_build_keys()
	_root.add_child(_detail)
	_detail.position = DETAIL_POSITION
	_root.add_child(_equipment)
	_root.add_child(_doll)
	_detail.action_requested.connect(act_on)
	_doll.item_chosen.connect(_show_item)
	inventory.changed.connect(_on_inventory_changed)
	inventory.equipment_changed.connect(_on_inventory_changed)
	inventory.coins_changed.connect(_show_coins)
	_show_coins(inventory.coins)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return

	# Abre quando o E sobe: E + clique troca a pegada da arma (WeaponHands), como no Elden Ring.
	if event.is_action_pressed(TOGGLE_ACTION):
		get_viewport().set_input_as_handled()
		WeaponHands.grip_combo_used = visible
		set_open(false)
	elif event.is_action_released(TOGGLE_ACTION):
		get_viewport().set_input_as_handled()
		set_open(not WeaponHands.grip_combo_used)
		WeaponHands.grip_combo_used = false


## Esc fecha antes do menu de opções ver a tecla.
func _input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed(CLOSE_ACTION):
		get_viewport().set_input_as_handled()
		set_open(false)

		return

	if event.is_action_pressed(NEXT_TAB_ACTION) or event.is_action_pressed(PREVIOUS_TAB_ACTION):
		get_viewport().set_input_as_handled()
		_step_tab(1 if event.is_action_pressed(NEXT_TAB_ACTION) else -1)

		return

	var key: InputEventKey = event as InputEventKey

	if key == null or not key.pressed or key.echo or chosen_item.is_empty():
		return

	if key.physical_keycode == LOCK_KEY:
		get_viewport().set_input_as_handled()
		inventory.toggle_lock(chosen_item)
	elif key.physical_keycode == DROP_KEY:
		get_viewport().set_input_as_handled()
		drop_chosen()


func set_open(should_open: bool) -> void:
	if should_open == visible:
		return

	visible = should_open
	get_tree().paused = should_open
	_sounds.play(InventorySounds.Kind.OPEN if should_open else InventorySounds.Kind.CLOSE)

	if not should_open:
		Input.mouse_mode = _mouse_mode_before

		return

	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_tab(tab)


func show_tab(shown_tab: ItemCatalog.Tab) -> void:
	var items: Array[StringName] = inventory.items_ordered(shown_tab, order)
	var kept_item: StringName = chosen_item if items.has(chosen_item) else &""

	tab = shown_tab
	_title.text = "Inventory / %s" % ItemCatalog.TAB_NAMES[shown_tab]
	_count.text = count_text(shown_tab, items.size())
	_empty.text = EMPTY_TEXT_BY_TAB[shown_tab]
	_empty.visible = items.is_empty() and shown_tab != ItemCatalog.Tab.EQUIPMENT
	_sort.visible = not items.is_empty()
	_scroll.visible = shown_tab != ItemCatalog.Tab.EQUIPMENT
	_equipment.visible = shown_tab == ItemCatalog.Tab.EQUIPMENT
	_show_coins(inventory.coins)
	_doll.show_inventory(inventory)

	if _equipment.visible:
		_count.text = "Defense %d" % inventory.total_stat(ItemCatalog.Stat.DEFENSE)
		_equipment.show_inventory(inventory)
		items = _worn_items()
	_sort.text = SORT_TEXT_BY_ORDER[order]

	for rail_tab in _tab_buttons:
		var is_shown: bool = rail_tab == shown_tab

		_tab_buttons[rail_tab].button_pressed = is_shown
		_tab_symbols[rail_tab].color = (
			InventoryStyle.CREAM_TEXT if is_shown else InventoryStyle.BEIGE
		)

	var cards: Array[StringName] = []

	# The Equipment tab shows the hero's board in the grid's place.
	if _scroll.visible:
		cards = items

	_fill_grid(cards)

	if kept_item.is_empty() and not items.is_empty():
		kept_item = items[0]

	choose(kept_item)
	_focus_chosen_card()


## Troca de aba pelo jogador (botão do trilho ou tecla): com o som da aba.
func switch_tab(next_tab: ItemCatalog.Tab) -> void:
	_sounds.play(InventorySounds.Kind.TAB)
	show_tab(next_tab)


## Equipa o item, ou o tira se já está equipado, com o som de cada um. Item que não se equipa
## (material) fica mudo.
func toggle_equip(item: StringName) -> void:
	var was_equipped: bool = inventory.is_equipped(item)

	if not was_equipped and not inventory.can_equip(item):
		return

	inventory.toggle_equip(item)
	_sounds.play(InventorySounds.Kind.UNEQUIP if was_equipped else InventorySounds.Kind.EQUIP)


## The count at the top: "Weapons 6 / 20" for a tab with places, "Materials 4" for stacks.
static func count_text(shown_tab: ItemCatalog.Tab, count: int) -> String:
	var places: int = Inventory.places_of(shown_tab)
	var name: String = ItemCatalog.TAB_NAMES[shown_tab]

	return PLACES_TEXT % [name, count, places] if places > 0 else "%s %d" % [name, count]


## Throws one of the chosen item away (not a locked one), with the unequip sound.
func drop_chosen() -> void:
	if inventory.discard(chosen_item):
		_sounds.play(InventorySounds.Kind.UNEQUIP)


## Steps to the next order (quality highest, lowest, type, name), keeping the chosen item.
func flip_sort() -> void:
	order = posmod(order + 1, Inventory.Order.size()) as Inventory.Order
	show_tab(tab)


## Os itens na ordem em que a grade os mostra.
func shown_items() -> Array[StringName]:
	var items: Array[StringName] = []

	items.assign(_cards.keys())

	return items


## O aviso da aba vazia, ou nada se a aba tem itens.
func empty_text() -> String:
	return _empty.text if _empty.visible else ""


func choose(item: StringName) -> void:
	var worn: StringName = inventory.equipped_in(ItemCatalog.slot_of(item)) if item else &""

	chosen_item = item
	_detail.show_item(
		item,
		inventory.count_of(item),
		_icons.icon_for(item) if item else null,
		inventory.is_equipped(item)
	)

	if inventory.is_locked(item):
		_detail.set_amount_text("Owned: %d   ·   Locked" % inventory.count_of(item))

	if not worn.is_empty():
		_detail.show_compare(ItemCatalog.compare_lines(item, worn), ItemCatalog.info(worn)["name"])

	inventory.mark_seen(item)

	for card_item in _cards:
		_cards[card_item].set_chosen(card_item == item)


## The comparison the right panel shows, a line per stat ("Damage  50  »  60").
func compare_text() -> String:
	return _detail.compare_text()


## O botão do painel: usa o consumível, equipa ou desequipa a arma.
func act_on(item: StringName) -> void:
	if inventory.can_use(item):
		inventory.use_item(item)
	else:
		inventory.toggle_equip(item)


## O nome que o painel da direita mostra.
func shown_name() -> String:
	return _detail.shown_name()


## O quadro de totais da aba Equipment.
func totals_text() -> String:
	return EquipmentPanel.totals_text(inventory)


## As linhas de status do painel do item escolhido.
func stats_text() -> String:
	return _detail.stats_text()


func _fill_grid(items: Array[StringName]) -> void:
	for card in _grid.get_children():
		_grid.remove_child(card)
		card.queue_free()

	_cards.clear()

	for item in items:
		var card: ItemCard = ItemCard.new(
			item,
			inventory.count_of(item),
			_icons.icon_for(item),
			inventory.is_equipped(item),
			"",
			0,
			inventory.is_new(item)
		)

		card.set_locked(inventory.is_locked(item))
		card.pressed.connect(_on_card_chosen.bind(item))
		card.equip_requested.connect(toggle_equip)
		card.focus_entered.connect(_on_card_chosen.bind(item))
		card.hovered.connect(_sounds.play.bind(InventorySounds.Kind.HOVER))
		_grid.add_child(card)
		_cards[item] = card


func _build_backdrop() -> void:
	var backdrop: ColorRect = ColorRect.new()
	var blur: ShaderMaterial = ShaderMaterial.new()

	blur.shader = BACKDROP_SHADER
	backdrop.material = blur
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	move_child(backdrop, 0)


func _build_rail() -> void:
	var rail: Panel = Panel.new()
	var rail_style: StyleBoxFlat = InventoryStyle.box(InventoryStyle.NIGHT, 0)

	rail_style.border_color = Color(InventoryStyle.BEIGE, 0.35)
	rail_style.border_width_right = 2
	rail_style.border_width_left = 2
	rail.add_theme_stylebox_override(&"panel", rail_style)
	rail.position = RAIL_RECT.position
	rail.size = RAIL_RECT.size
	_root.add_child(rail)

	for rail_tab in ItemCatalog.TAB_NAMES:
		_add_tab_button(rail_tab)


func _add_tab_button(rail_tab: ItemCatalog.Tab) -> void:
	var button: Button = Button.new()
	var symbol: TabSymbol = TabSymbol.new()
	var top: float = RAIL_TOP + RAIL_STEP * _tab_buttons.size()
	var pill: StyleBoxFlat = InventoryStyle.box(InventoryStyle.CREAM, int(TAB_SIZE * 0.5))

	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override(&"normal", InventoryStyle.box(Color(1, 1, 1, 0.08), 38))
	button.add_theme_stylebox_override(&"hover", InventoryStyle.box(Color(1, 1, 1, 0.18), 38))
	button.add_theme_stylebox_override(&"pressed", pill)
	button.add_theme_stylebox_override(&"hover_pressed", pill)
	button.position = Vector2(RAIL_RECT.position.x + 12.0, top)
	button.size = Vector2(TAB_SIZE, TAB_SIZE)
	button.pressed.connect(switch_tab.bind(rail_tab))
	symbol.tab = rail_tab
	symbol.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(symbol)
	_root.add_child(button)
	_tab_buttons[rail_tab] = button
	_tab_symbols[rail_tab] = symbol


func _build_grid() -> void:
	var margin: MarginContainer = MarginContainer.new()

	_scroll.position = GRID_RECT.position
	_scroll.size = GRID_RECT.size
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_root.add_child(_scroll)

	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		margin.add_theme_constant_override(side, GRID_MARGIN)

	_scroll.add_child(margin)
	_grid.columns = GRID_COLUMNS
	_grid.add_theme_constant_override(&"h_separation", int(GRID_GAP))
	_grid.add_theme_constant_override(&"v_separation", int(GRID_GAP))
	margin.add_child(_grid)


## The bar of keys at the bottom: each key drawn as a cap with what it does.
func _build_keys() -> void:
	var bar: HBoxContainer = HBoxContainer.new()
	var hints: Array[Array] = [
		[["Tab", "Shift+Tab"], "Change tab"],
		[["Arrows"], "Move"],
		[["Enter"], "Equip or use"],
		[[OS.get_keycode_string(LOCK_KEY)], "Lock"],
		[[OS.get_keycode_string(DROP_KEY)], "Drop"],
		[[InputHints.key_of(TOGGLE_ACTION), "Esc"], "Close"],
	]
	var shade: Panel = Panel.new()

	shade.add_theme_stylebox_override(&"panel", InventoryStyle.box(Color(0.0, 0.0, 0.0, 0.35), 0))
	shade.position = KEYS_RECT.position
	shade.size = KEYS_RECT.size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override(&"separation", KEYS_GAP)
	bar.position = KEYS_RECT.position
	bar.size = KEYS_RECT.size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bar)

	for hint in hints:
		bar.add_child(InventoryStyle.key_hint(hint[0], hint[1], KEYS_SIZE, InventoryStyle.CREAM))


## What the hero wears, in the order of the body's places (the Equipment tab's choices).
func _worn_items() -> Array[StringName]:
	var worn: Array[StringName] = []

	for slot in ItemCatalog.SLOT_NAMES:
		if not inventory.equipped_in(slot).is_empty():
			worn.append(inventory.equipped_in(slot))

	return worn


func _build_empty_text() -> void:
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.position = Vector2(GRID_RECT.position.x + GRID_MARGIN, 400.0)
	_empty.size = Vector2(GRID_WIDTH, 160.0)
	_empty.visible = false
	_root.add_child(_empty)


func _build_sort() -> void:
	var pill: StyleBoxFlat = InventoryStyle.box(InventoryStyle.CREAM, int(SORT_RECT.size.y * 0.5))
	var pill_hover: StyleBoxFlat = InventoryStyle.box(Color.WHITE, int(SORT_RECT.size.y * 0.5))

	_sort.focus_mode = Control.FOCUS_NONE
	_sort.add_theme_font_override(&"font", InventoryStyle.font(800))
	_sort.add_theme_font_size_override(&"font_size", 24)
	_sort.add_theme_color_override(&"font_color", InventoryStyle.CREAM_TEXT)
	_sort.add_theme_color_override(&"font_hover_color", InventoryStyle.CREAM_TEXT)
	_sort.add_theme_color_override(&"font_pressed_color", InventoryStyle.CREAM_TEXT)
	_sort.add_theme_stylebox_override(&"normal", pill)
	_sort.add_theme_stylebox_override(&"hover", pill_hover)
	_sort.add_theme_stylebox_override(&"pressed", pill)
	_sort.position = SORT_RECT.position
	_sort.size = SORT_RECT.size
	_sort.pressed.connect(flip_sort)
	_root.add_child(_sort)


func _build_top() -> void:
	var close: Button = Button.new()
	var ring: StyleBoxFlat = InventoryStyle.box(InventoryStyle.CREAM, 34)

	ring.border_color = Color(InventoryStyle.CREAM_TEXT, 0.6)
	ring.set_border_width_all(4)
	_title.position = Vector2(186.0, 40.0)
	_root.add_child(_title)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.position = Vector2(1360.0, 42.0)
	_count.size = Vector2(420.0, 40.0)
	_root.add_child(_count)
	_coins = InventoryStyle.add_coin_badge(_root, Vector2(1240.0, 46.0))
	close.text = "X"
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_override(&"font", InventoryStyle.font(900))
	close.add_theme_font_size_override(&"font_size", 30)
	close.add_theme_color_override(&"font_color", InventoryStyle.CREAM_TEXT)
	close.add_theme_color_override(&"font_hover_color", InventoryStyle.CREAM_TEXT)
	close.add_theme_stylebox_override(&"normal", ring)
	close.add_theme_stylebox_override(&"hover", ring)
	close.add_theme_stylebox_override(&"pressed", ring)
	close.position = Vector2(1800.0, 30.0)
	close.size = Vector2(64.0, 64.0)
	close.pressed.connect(set_open.bind(false))
	_root.add_child(close)


func coins_text() -> String:
	return _coins.text


func _show_coins(coins: int) -> void:
	_coins.text = "%d coins" % coins


func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var scale: float = screen.y / REFERENCE_SIZE.y

	_root.scale = Vector2(scale, scale)
	_root.position = Vector2((screen.x - REFERENCE_SIZE.x * scale) * 0.5, 0.0)


func _on_inventory_changed() -> void:
	if visible:
		show_tab(tab)


## Um cartão da aba Equipment: a aba da peça abre com ela escolhida.
func _show_item(item: StringName) -> void:
	chosen_item = item
	switch_tab(ItemCatalog.info(item)["tab"])


## Um cartão escolhido por clique ou pelo teclado; escolher o que já estava (o foco que a abertura
## dá ao primeiro cartão) não toca nada.
func _on_card_chosen(item: StringName) -> void:
	if item != chosen_item:
		_sounds.play(InventorySounds.Kind.SELECT)

	choose(item)


func _step_tab(step: int) -> void:
	var tabs: Array = _tab_buttons.keys()
	var index: int = posmod(tabs.find(tab) + step, tabs.size())

	switch_tab(tabs[index])


func _focus_chosen_card() -> void:
	if not visible or not _cards.has(chosen_item):
		return

	_cards[chosen_item].grab_focus()
