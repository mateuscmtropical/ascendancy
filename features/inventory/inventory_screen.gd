class_name InventoryScreen
extends CanvasLayer
## O inventário no jeito do Genshin: o jogo pausa e fica borrado atrás; trilho de abas à esquerda
## (BagRail), "Inventory / Aba" no topo com a contagem e o fechar à direita, grade de cartões pela
## raridade (BagGrid) e o painel do item escolhido à direita (InventoryDetail); embaixo, ordenar
## pela qualidade. A tecla do inventário abre
## e fecha; Esc fecha; as setas andam pela grade e Tab/Shift+Tab trocam de aba. As armas se
## equipam e desequipam pelo botão do painel, por duplo clique no cartão ou por Enter/A nele; os
## consumíveis se usam pelo botão do painel. As moedas ficam sempre à vista no topo, ao lado da
## contagem, como o Mora no inventário do Genshin. Textos em inglês (o jogo sai primeiro em inglês).
## Three fixed zones fill the screen: the grid on the left (it scrolls), the hero with his seven
## places in the middle (HeroDoll) and the chosen item on the right, which compares a piece not worn
## with the one worn in its place. A bar at the bottom names the keys. The sort button steps through
## quality (highest, lowest), type and name. A piece that came in shows "New" until it is chosen.
## Clicking a place of the hero's body shows only what goes in it, as Elden Ring does: the place is
## lit, a gold tag over the grid names it, and a double click equips right there (a sword in the
## left hand, if that is the place). The tag, the place again or any tab brings everything back.

const TOGGLE_ACTION: StringName = &"inventory"
const CLOSE_ACTION: StringName = &"toggle_menu"
const NEXT_TAB_ACTION: StringName = &"ui_focus_next"
## With the bag open: lock or free the chosen piece, throw one away (Inventory rules).
const LOCK_KEY: Key = KEY_F
const DROP_KEY: Key = KEY_X
const PLACES_TEXT: String = "%s %d / %d"
const PREVIOUS_TAB_ACTION: StringName = &"ui_focus_prev"
const REFERENCE_SIZE: Vector2 = Vector2(1920.0, 1080.0)
## The left zone: the grid of cards, and the tag of the chosen place over it (the cards go down).
const GRID_RECT: Rect2 = Rect2(176.0, 120.0, 510.0, 830.0)
const PLACE_TAG_AT: Vector2 = Vector2(186.0, 116.0)
const PLACE_TAG_HEIGHT: float = 46.0
const PLACE_TAG_PADDING: float = 48.0
const PLACE_TAG_ROOM: float = 50.0
const PLACE_TAG_TEXT: String = "%s  ×"
const WORN_TEXT: String = "Owned: %d   ·   Unequip it first"
const EMPTY_PLACE_TEXT: String = "Nothing in your bag\ngoes here yet."
const HAND_PLACES: Array[ItemCatalog.Slot] = [ItemCatalog.Slot.MAIN_HAND, ItemCatalog.Slot.OFF_HAND]
const SORT_RECT: Rect2 = Rect2(186.0, 958.0, 340.0, 52.0)
## The right zone: the chosen item.
const DETAIL_POSITION: Vector2 = Vector2(1280.0, 130.0)
## The bar of keys along the bottom.
const KEYS_RECT: Rect2 = Rect2(158.0, 1024.0, 1762.0, 56.0)
const KEYS_SIZE: int = 22
const KEYS_GAP: int = 44
## A moeda e o saldo no topo, à esquerda da contagem da aba.
const EMPTY_TEXT_BY_TAB: Dictionary[ItemCatalog.Tab, String] = {
	ItemCatalog.Tab.WEAPONS: "No weapons in your bag.",
	ItemCatalog.Tab.APPAREL:
	"Nothing to wear yet.\nThe armorer and the tailor sell clothes and armor.",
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
## The place of the body the grid shows the things for; NONE: the whole tab.
var place: ItemCatalog.Slot = ItemCatalog.Slot.NONE
var chosen_item: StringName = &""
var order: Inventory.Order = Inventory.Order.RAREST_FIRST

var _root: Control = Control.new()
var _icons: ItemIcons
var _rail: BagRail = BagRail.new()
var _grid: BagGrid
var _place_tag: Button = Button.new()
var _title: Label = InventoryStyle.label("", 30, InventoryStyle.BEIGE)
var _count: Label = InventoryStyle.label("", 28, InventoryStyle.BEIGE)
## O dinheiro dela, no topo ao lado da contagem (pedido do dono).
var _coins: Label
var _empty: Label = InventoryStyle.label("", 28, Color(InventoryStyle.BEIGE, 0.8))
var _sort: Button = Button.new()
var _detail: InventoryDetail = InventoryDetail.new()
var _doll: HeroDoll
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _sounds: InventorySounds = InventorySounds.new()


func _ready() -> void:
	layer = 20
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(AdminPanel.MOUSE_GROUP)
	_icons = ItemIcons.shared_in(self)
	_grid = BagGrid.new(_icons)
	_doll = HeroDoll.new(_icons)
	add_child(_sounds)
	add_child(_root)
	InventoryStyle.add_backdrop(self, BACKDROP_SHADER)
	_root.add_child(_rail)
	_build_top()
	_root.add_child(_grid)
	_build_place_tag()
	_build_empty_text()
	_build_sort()
	_build_keys()
	_root.add_child(_detail)
	_detail.position = DETAIL_POSITION
	_root.add_child(_doll)
	_rail.tab_pressed.connect(switch_tab)
	_grid.item_chosen.connect(_on_card_chosen)
	_grid.equip_requested.connect(_equip_here)
	_grid.card_hovered.connect(_sounds.play.bind(InventorySounds.Kind.HOVER))
	_detail.action_requested.connect(act_on)
	_detail.hand_requested.connect(toggle_equip)
	_detail.hand_pointed.connect(_compare_in)
	_doll.place_chosen.connect(show_place)
	inventory.coins_changed.connect(_show_coins)
	_show_coins(inventory.coins)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	# Abre quando o E sobe: E + clique troca a pegada da arma (WeaponHands), como no Elden Ring.
	if event.is_action_pressed(TOGGLE_ACTION):
		if not visible and not _can_open():
			return
		get_viewport().set_input_as_handled()
		WeaponHands.grip_combo_used = visible
		set_open(false)
	elif event.is_action_released(TOGGLE_ACTION):
		if WeaponHands.grip_combo_used:
			WeaponHands.grip_combo_used = false
			get_viewport().set_input_as_handled()
			return
		if not _can_open():
			return
		get_viewport().set_input_as_handled()
		set_open(true)


func is_open() -> bool:
	return visible


func _can_open() -> bool:
	var player: PlayerController = get_parent() as PlayerController
	if get_tree().paused or AdminPanel.others_hold_mouse(self):
		return false
	return player == null or player.is_input_enabled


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
		switch_tab(BagRail.neighbour(tab, 1 if event.is_action_pressed(NEXT_TAB_ACTION) else -1))

		return

	var key: InputEventKey = event as InputEventKey

	if key == null or not key.pressed or key.echo or chosen_item.is_empty():
		return

	if key.physical_keycode == LOCK_KEY:
		get_viewport().set_input_as_handled()
		inventory.marks.toggle_lock(chosen_item)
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
		inventory.changed.disconnect(_refresh)
		inventory.equipment_changed.disconnect(_refresh)
		Input.mouse_mode = _mouse_mode_before

		return

	# Listening from here on, the bag hears after the hero's hands (WeaponHands), which let go of the
	# two-handed grip when the gear changes: the damage it writes is the one he is left with.
	inventory.changed.connect(_refresh)
	inventory.equipment_changed.connect(_refresh)
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_tab(tab)


## The whole tab, for no place in particular.
func show_tab(shown_tab: ItemCatalog.Tab) -> void:
	place = ItemCatalog.Slot.NONE
	tab = shown_tab
	_refresh()


## Only what goes in that place of the body, with what is worn there chosen; the same place again
## brings the whole tab back.
func show_place(asked: ItemCatalog.Slot) -> void:
	_sounds.play(InventorySounds.Kind.TAB)

	if asked == place or asked == ItemCatalog.Slot.NONE:
		show_tab(tab)

		return

	place = asked
	tab = ItemCatalog.Tab.WEAPONS if asked in HAND_PLACES else ItemCatalog.Tab.APPAREL
	chosen_item = inventory.equipped_in(asked)
	_refresh()


func _refresh() -> void:
	var all_items: Array[StringName] = inventory.items_in(tab, order)
	var has_place: bool = place != ItemCatalog.Slot.NONE
	var items: Array[StringName] = (
		all_items.filter(WornGear.fits.bind(place)) if has_place else all_items
	)
	var room: float = PLACE_TAG_ROOM if has_place else 0.0

	_title.text = "Inventory / %s" % ItemCatalog.TAB_NAMES[tab]
	_count.text = count_text(tab, all_items.size())
	_empty.text = EMPTY_PLACE_TEXT if has_place else EMPTY_TEXT_BY_TAB[tab]
	_empty.visible = items.is_empty()
	_sort.visible = not items.is_empty()
	_sort.text = SORT_TEXT_BY_ORDER[order]
	_grid.position = GRID_RECT.position + Vector2(0.0, room)
	_grid.size = GRID_RECT.size - Vector2(0.0, room)
	_show_place_tag()
	_show_coins(inventory.coins)
	_doll.show_inventory(inventory, place)
	_rail.light(tab)
	_grid.fill(items, inventory)

	if not items.has(chosen_item):
		chosen_item = &"" if items.is_empty() else items[0]

	choose(chosen_item)

	if not visible:
		return

	if items.is_empty():
		_doll.focus_place(place)
	else:
		_grid.focus(chosen_item)


## Troca de aba pelo jogador (botão do trilho ou tecla): com o som da aba.
func switch_tab(next_tab: ItemCatalog.Tab) -> void:
	_sounds.play(InventorySounds.Kind.TAB)
	show_tab(next_tab)


## Equipa o item, ou o tira se já está equipado, com o som de cada um; com uma mão pedida, só nela.
## Item que não se equipa (material) fica mudo.
func toggle_equip(item: StringName, hand: ItemCatalog.Slot = ItemCatalog.Slot.NONE) -> void:
	var was_equipped: bool = (
		inventory.is_equipped(item)
		if hand == ItemCatalog.Slot.NONE
		else inventory.equipped_in(hand) == item
	)

	if not was_equipped and not inventory.can_equip(item):
		return

	inventory.toggle_equip(item, hand)
	_sounds.play(InventorySounds.Kind.UNEQUIP if was_equipped else InventorySounds.Kind.EQUIP)


## The count at the top: "Weapons 6 / 20" for a tab with places, "Materials 4" for stacks.
static func count_text(shown_tab: ItemCatalog.Tab, count: int) -> String:
	var places: int = Inventory.BAG_PLACES_BY_TAB.get(shown_tab, 0)
	var name: String = ItemCatalog.TAB_NAMES[shown_tab]
	return PLACES_TEXT % [name, count, places] if places > 0 else "%s %d" % [name, count]


## Throws one of the chosen item away, with the unequip sound; not a locked one, nor the worn one,
## and then the panel says why.
func drop_chosen() -> void:
	var owned: int = inventory.count_of(chosen_item)
	if inventory.marks.is_locked(chosen_item) or owned <= 0:
		return
	if inventory.sellable_count(chosen_item) <= 0:
		_detail.set_amount_text(WORN_TEXT % owned)
		return
	inventory.remove_item(chosen_item, 1)
	_sounds.play(InventorySounds.Kind.UNEQUIP)


## Steps to the next order (quality highest, lowest, type, name), keeping the chosen item.
func flip_sort() -> void:
	order = posmod(order + 1, Inventory.Order.size()) as Inventory.Order
	_refresh()


## Os itens na ordem em que a grade os mostra.
func shown_items() -> Array[StringName]:
	return _grid.items()


## O aviso da aba vazia, ou nada se a aba tem itens.
func empty_text() -> String:
	return _empty.text if _empty.visible else ""


func choose(item: StringName) -> void:
	chosen_item = item
	_detail.show_item(
		item,
		inventory.count_of(item),
		_icons.icon_for(item) if item else null,
		inventory.get_parent(),
		inventory.is_equipped(item)
	)

	if inventory.marks.is_locked(item):
		_detail.set_amount_text("Owned: %d   ·   Locked" % inventory.count_of(item))

	if HAND_PLACES.all(func(hand: ItemCatalog.Slot) -> bool: return WornGear.fits(item, hand)):
		_detail.offer_hands(
			HAND_PLACES.filter(
				func(hand: ItemCatalog.Slot) -> bool: return inventory.equipped_in(hand) == item
			)
		)

	_compare_in(place)
	inventory.marks.mark_seen(item)
	_grid.light(item)


## Whether the item's card in the grid shows the gold "New" tag.
func shows_new(item: StringName) -> bool:
	var card: ItemCard = _grid.card_of(item)
	return card != null and card.is_new_shown()


## The comparison the right panel shows, a line per stat ("Damage  50  »  60").
func compare_text() -> String:
	return _detail.compare_text()


## O botão do painel: usa o consumível, equipa ou desequipa a arma.
func act_on(item: StringName) -> void:
	if inventory.can_use(item):
		inventory.use_item(item)
	else:
		toggle_equip(item)


## O nome que o painel da direita mostra.
func shown_name() -> String:
	return _detail.shown_name()


## Os totais embaixo do boneco.
func totals_text() -> String:
	return HeroTotals.text_of(inventory)


## The tag of the place the grid is showing the things for ("Head  ×"), or nothing.
func place_text() -> String:
	return _place_tag.text if _place_tag.visible else ""


## As linhas de status do painel do item escolhido.
func stats_text() -> String:
	return _detail.stats_text()


## A double click or Enter on a card: food is used; gear goes in the place on show, or in its own.
func _equip_here(item: StringName) -> void:
	if inventory.can_use(item):
		act_on(item)
	else:
		toggle_equip(item, place)


## The panel weighs the chosen item against what is worn in that place (NONE, or a place it does not
## go in: its own).
func _compare_in(asked: ItemCatalog.Slot) -> void:
	var is_asked: bool = asked != ItemCatalog.Slot.NONE and WornGear.fits(chosen_item, asked)
	var worn: StringName = inventory.equipped_in(
		asked if is_asked else ItemCatalog.slot_of(chosen_item)
	)

	_detail.show_compare(
		(
			[] as Array[Array]
			if worn.is_empty()
			else ItemStats.compare_lines(chosen_item, worn, inventory.get_parent())
		),
		ItemCatalog.info(worn).get("name", "")
	)


## The tag of the place on show, over the cards; pressing it takes it off.
func _build_place_tag() -> void:
	InventoryStyle.style_pill(_place_tag, Rect2(PLACE_TAG_AT, Vector2(0.0, PLACE_TAG_HEIGHT)))
	_place_tag.pressed.connect(func() -> void: show_place(ItemCatalog.Slot.NONE))
	_root.add_child(_place_tag)

	for state: StringName in [&"normal", &"pressed"]:
		_place_tag.add_theme_stylebox_override(
			state, InventoryStyle.box(InventoryStyle.COIN_GOLD, int(PLACE_TAG_HEIGHT * 0.5))
		)

	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		_place_tag.add_theme_color_override(state, InventoryStyle.KEY_CAP_INK)


func _show_place_tag() -> void:
	_place_tag.visible = place != ItemCatalog.Slot.NONE
	_place_tag.text = PLACE_TAG_TEXT % ItemCatalog.SLOT_NAMES.get(place, "")
	_place_tag.size.x = _place_tag.get_minimum_size().x + PLACE_TAG_PADDING


## The bar of keys at the bottom: each key drawn as a cap with what it does.
func _build_keys() -> void:
	var hints: Array[Array] = [
		[["Tab", "Shift+Tab"], "Change tab"],
		[["Arrows"], "Move"],
		[["Enter"], "Equip or use"],
		[[OS.get_keycode_string(LOCK_KEY)], "Lock"],
		[[OS.get_keycode_string(DROP_KEY)], "Drop"],
		[[InputHints.key_of(TOGGLE_ACTION), "Esc"], "Close"],
	]

	_root.add_child(InventoryStyle.keys_bar(KEYS_RECT, hints, KEYS_SIZE, KEYS_GAP))


func _build_empty_text() -> void:
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.position = Vector2(GRID_RECT.position.x + BagGrid.MARGIN, 400.0)
	_empty.size = Vector2(BagGrid.WIDTH, 160.0)
	_empty.visible = false
	_root.add_child(_empty)


func _build_sort() -> void:
	InventoryStyle.style_pill(_sort, SORT_RECT)
	_sort.pressed.connect(flip_sort)
	_root.add_child(_sort)


func _build_top() -> void:
	_title.position = Vector2(186.0, 40.0)
	_root.add_child(_title)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.position = Vector2(1360.0, 42.0)
	_count.size = Vector2(420.0, 40.0)
	_root.add_child(_count)
	_coins = InventoryStyle.add_coin_badge(_root, Vector2(1240.0, 46.0))
	_root.add_child(InventoryStyle.close_button(set_open.bind(false)))


func coins_text() -> String:
	return _coins.text


func _show_coins(coins: int) -> void:
	_coins.text = "%d coins" % coins


func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var scale: float = screen.y / REFERENCE_SIZE.y
	_root.scale = Vector2(scale, scale)
	_root.position = Vector2((screen.x - REFERENCE_SIZE.x * scale) * 0.5, 0.0)


## Um cartão escolhido por clique ou pelo teclado; escolher o que já estava (o foco que a abertura
## dá ao primeiro cartão) não toca nada.
func _on_card_chosen(item: StringName) -> void:
	if item != chosen_item:
		_sounds.play(InventorySounds.Kind.SELECT)
	choose(item)
