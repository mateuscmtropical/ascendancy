class_name ShopScreen
extends CanvasLayer
## A loja de um lojista da praça, com a mesma cara do inventário (InventoryStyle, ItemCard,
## InventoryDetail): fundo borrado, trilho com as abas Buy e Sell à esquerda, "Loja / Aba" no topo
## com o saldo de moedas e o fechar à direita, grade de cartões com o preço no rodapé e o painel do
## item com o botão de comprar ou vender. Buy mostra a vitrine da loja (ShopCatalog); Sell, tudo
## o que o jogador pode vender (o equipado fica). O jogo pausa como no inventário; Esc, a tecla
## de interagir ou o X fecham, Tab/Shift+Tab trocam de aba e E não abre o inventário por cima. O
## lojista fala ao abrir, ao fechar, a cada compra e venda e quando as moedas não pagam
## (Valheim, Genshin). Na do ferreiro que sabe temperar (Temper), a aba Temper troca ferro da
## Corrente e moedas por arma mais forte. As contas são do Inventory; aqui só se pede.

signal closed

enum Mode { BUY, SELL, TEMPER }

const GROUP: StringName = &"shop_screen"
const CLOSE_ACTIONS: Array[StringName] = [&"toggle_menu", &"interact"]
## Com a loja aberta, estas teclas não chegam a mais ninguém (o inventário abriria por cima e,
## ao fechar, despausaria o jogo embaixo da loja).
const SWALLOWED_ACTIONS: Array[StringName] = [&"inventory", &"level_up"]
const NEXT_TAB_ACTION: StringName = &"ui_focus_next"
const PREVIOUS_TAB_ACTION: StringName = &"ui_focus_prev"
const MODE_NAMES: Dictionary[Mode, String] = {
	Mode.BUY: "Buy", Mode.SELL: "Sell", Mode.TEMPER: "Temper"
}
const EMPTY_TEXT_BY_MODE: Dictionary[Mode, String] = {
	Mode.BUY: "Sold out.",
	Mode.SELL: "Nothing this shop will buy.\nEach shop only buys goods of its own trade.",
	Mode.TEMPER: "No weapon of yours can take more chain iron.",
}
const REFERENCE_SIZE: Vector2 = Vector2(1920.0, 1080.0)
const RAIL_RECT: Rect2 = Rect2(46.0, 0.0, 100.0, 1080.0)
const RAIL_TOP: float = 150.0
const RAIL_STEP: float = 116.0
const TAB_SIZE: float = 76.0
const GRID_ORIGIN: Vector2 = Vector2(250.0, 150.0)
const GRID_COLUMNS: int = 5
const GRID_GAP: float = 26.0
const OPEN_SOUND: AudioStream = preload("res://art/audio/shop_open.wav")
const CLOSE_SOUND: AudioStream = preload("res://art/audio/shop_close.wav")
const BUY_SOUND: AudioStream = preload("res://art/audio/shop_buy.wav")
const SELL_SOUND: AudioStream = preload("res://art/audio/shop_sell.wav")
const TEMPER_SOUND: AudioStream = preload("res://art/audio/knight/knight_ward.tres")
const POOR_SOUND: AudioStream = preload("res://art/audio/ui_click.wav")
## Trilha das lojas (Google Flow, CREDITS.md) no lugar da música do mundo, que fica parada.
const SHOP_MUSIC: AudioStream = preload("res://art/audio/music/shop.ogg")
const SHOP_MUSIC_DB: float = -12.0
## O seletor de quantidade fica no painel, logo acima do botão de comprar ou vender.
const QUANTITY_OFFSET: Vector2 = Vector2(30.0, 554.0)
const BACKDROP_SHADER: Shader = preload("res://features/inventory/inventory_backdrop.gdshader")

var shop: ShopCatalog.Shop = ShopCatalog.Shop.SMITH
var mode: Mode = Mode.BUY
var chosen_item: StringName = &""

var _inventory: Inventory
var _root: Control = Control.new()
var _grid: GridContainer = GridContainer.new()
var _title: Label = InventoryStyle.label("", 30, InventoryStyle.BEIGE)
var _coins: Label
var _empty: Label = InventoryStyle.label("", 28, Color(InventoryStyle.BEIGE, 0.8))
var _tab_buttons: Dictionary[Mode, Button] = {}
var _cards: Dictionary[StringName, ItemCard] = {}
var _icons: ItemIcons = ItemIcons.new()
var _detail: InventoryDetail = InventoryDetail.new()
var _quantity: QuantityPicker = QuantityPicker.new()
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()
var _voice: AudioStreamPlayer = AudioStreamPlayer.new()
var _music: AudioStreamPlayer = AudioStreamPlayer.new()
var _act_by_mode: Dictionary[Mode, Callable] = {Mode.BUY: buy, Mode.SELL: sell, Mode.TEMPER: temper}


func _ready() -> void:
	layer = 20
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)
	add_child(_icons)
	add_child(_sound)
	add_child(_voice)
	_music.stream = SHOP_MUSIC
	_music.bus = &"Music"
	_music.volume_db = SHOP_MUSIC_DB
	add_child(_music)
	add_child(_root)
	_build_backdrop()
	_build_rail()
	_build_top()
	_grid.columns = GRID_COLUMNS
	_grid.position = GRID_ORIGIN
	_grid.add_theme_constant_override(&"h_separation", int(GRID_GAP))
	_grid.add_theme_constant_override(&"v_separation", int(GRID_GAP))
	_root.add_child(_grid)
	_build_empty_text()
	_root.add_child(_detail)
	_detail.action_requested.connect(act_on)
	_quantity.position = InventoryDetail.PANEL_RECT.position + QUANTITY_OFFSET
	_root.add_child(_quantity)
	_quantity.changed.connect(_show_price)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return

	# Também o soltar: o inventário abre quando o E sobe (WeaponHands.grip_combo_used).
	if SWALLOWED_ACTIONS.any(event.is_action):
		get_viewport().set_input_as_handled()

		return

	if _is_any_pressed(event, CLOSE_ACTIONS):
		get_viewport().set_input_as_handled()
		close()

		return

	if event.is_action_pressed(NEXT_TAB_ACTION) or event.is_action_pressed(PREVIOUS_TAB_ACTION):
		get_viewport().set_input_as_handled()
		_turn_tab(1 if event.is_action_pressed(NEXT_TAB_ACTION) else -1)


## Abre a loja na aba Buy: o jogo pausa, o mouse se solta e o lojista cumprimenta.
func open_shop(opened_shop: ShopCatalog.Shop) -> void:
	_inventory = get_tree().get_first_node_in_group(Inventory.GROUP) as Inventory

	if visible or _inventory == null:
		return

	shop = opened_shop
	visible = true
	get_tree().paused = true
	_mouse_mode_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play(OPEN_SOUND)
	_say(ShopCatalog.Line.GREETING)
	get_tree().call_group(Soundscape.GROUP, &"hold_music", true)
	_music.play()
	chosen_item = &""
	_tab_buttons[Mode.TEMPER].visible = _open_modes().has(Mode.TEMPER)
	show_mode(Mode.BUY)


func close() -> void:
	if not visible:
		return

	visible = false
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode_before
	_play(CLOSE_SOUND)
	_say(ShopCatalog.Line.FAREWELL)
	_music.stop()
	get_tree().call_group(Soundscape.GROUP, &"hold_music", false)
	closed.emit()


## As abas desta loja: temperar é só com o ferreiro, e só depois que ele aprendeu.
func _open_modes() -> Array[Mode]:
	var modes: Array[Mode] = [Mode.BUY, Mode.SELL]

	if shop == ShopCatalog.Shop.SMITH and Temper.is_known():
		modes.append(Mode.TEMPER)

	return modes


func _turn_tab(step: int) -> void:
	var modes: Array[Mode] = _open_modes()

	show_mode(modes[posmod(modes.find(mode) + step, modes.size())])


func show_mode(shown_mode: Mode) -> void:
	var items: Array[StringName] = shown_items_for(shown_mode)
	var kept_item: StringName = chosen_item if items.has(chosen_item) else &""

	mode = shown_mode
	_title.text = "%s / %s" % [ShopCatalog.SHOPS[shop]["name"], MODE_NAMES[shown_mode]]
	_coins.text = "%d coins" % _inventory.coins
	_empty.text = EMPTY_TEXT_BY_MODE[shown_mode]
	_empty.visible = items.is_empty()

	for tab_mode in _tab_buttons:
		_tab_buttons[tab_mode].button_pressed = tab_mode == shown_mode

	_fill_grid(items)

	if kept_item.is_empty() and not items.is_empty():
		kept_item = items[0]

	choose(kept_item)


## Os itens da aba: a vitrine da loja (Buy) ou o que o jogador pode vender (Sell), raro primeiro.
func shown_items_for(shown_mode: Mode) -> Array[StringName]:
	var items: Array[StringName] = []

	if shown_mode == Mode.BUY:
		return ShopCatalog.stock_of(shop)

	if shown_mode == Mode.TEMPER:
		return TemperPanel.workable(_inventory)

	for tab in ItemCatalog.TAB_NAMES:
		items.append_array(_inventory.items_in(tab).filter(_is_sellable))

	return items


func shown_items() -> Array[StringName]:
	var items: Array[StringName] = []

	items.assign(_cards.keys())

	return items


func choose(item: StringName) -> void:
	var count: int = _inventory.count_of(item) if item else 0
	var price: int = _price_of(item)
	var is_short: bool = mode == Mode.BUY and price > _inventory.coins
	var shortage: String = "   Not enough coins" if is_short else ""

	chosen_item = item
	_detail.show_item(item, count, _icons.icon_for(item) if item else null, _inventory.get_parent())
	_quantity.visible = not item.is_empty()

	for card_item in _cards:
		_cards[card_item].set_chosen(card_item == item)

	if item and mode == Mode.TEMPER:
		_quantity.visible = false
		TemperPanel.show_on(_detail, item, _inventory, _icons)
	elif item:
		_detail.set_amount_text("Owned: %d   Price: %d coins%s" % [count, price, shortage])
		_quantity.reset(max_quantity(item))


## Quantos dá para levar de uma vez: o que as moedas pagam (compra) ou o que sobra fora da mão
## (venda).
func max_quantity(item: StringName) -> int:
	var price: int = _price_of(item)

	if mode == Mode.SELL:
		return _inventory.sellable_count(item)

	return _inventory.coins / price if price > 0 else 0


## Escolhe quantos levar (de 1 até max_quantity).
func set_quantity(quantity: int) -> void:
	_quantity.set_quantity(quantity)


func quantity() -> int:
	return _quantity.quantity


## O botão do painel: compra ou vende o item, conforme a aba.
func act_on(item: StringName) -> void:
	var act: Callable = _act_by_mode[mode]

	# Em Temper o painel mostra a arma como vai ficar; quem vai à forja é a escolhida.
	act.call(chosen_item if mode == Mode.TEMPER else item)


## Compra a quantidade escolhida pelo preço da loja; sem moedas, o lojista avisa.
func buy(item: StringName) -> bool:
	var was_bought: bool = _inventory.buy(item, ItemCatalog.buy_price(item), quantity())

	_play(BUY_SOUND if was_bought else POOR_SOUND)
	_say(ShopCatalog.Line.BUY if was_bought else ShopCatalog.Line.POOR)
	show_mode(mode)

	return was_bought


## Vende a quantidade escolhida pela metade do valor (o equipado não sai).
func sell(item: StringName) -> bool:
	var was_sold: bool = _inventory.sell(item, ItemCatalog.sell_price(item), quantity())

	if was_sold:
		_play(SELL_SOUND)
		_say(ShopCatalog.Line.SELL)

	show_mode(mode)

	return was_sold


## Reforça a arma escolhida; ela fica escolhida, para seguir subindo.
func temper(item: StringName) -> bool:
	var better: StringName = Temper.next(item)
	var was_done: bool = Temper.work(_inventory, item)

	_play(TEMPER_SOUND if was_done else POOR_SOUND)
	_say(ShopCatalog.Line.BUY if was_done else ShopCatalog.Line.POOR)

	if was_done:
		chosen_item = better

	show_mode(mode)

	return was_done


## O texto da faixa do canto do cartão do item ("Owned x2", "Equipped" ou vazio).
func card_tag_of(item: StringName) -> String:
	return _cards[item].tag_text


func coins_text() -> String:
	return _coins.text


func action_text() -> String:
	return _detail.action_text()


## O botão com preço x quantidade = total; na venda, só se há tantos fora da mão.
func _show_price(count: int) -> void:
	var price: int = _price_of(chosen_item)
	var can_act: bool = mode == Mode.BUY or _inventory.sellable_count(chosen_item) >= count

	if chosen_item.is_empty() or mode == Mode.TEMPER:
		return

	_detail.set_action(
		"%s  ·  %d × %d = %d coins" % [MODE_NAMES[mode], count, price, count * price], can_act
	)


func _price_of(item: StringName) -> int:
	if item.is_empty():
		return 0

	return ItemCatalog.buy_price(item) if mode == Mode.BUY else ItemCatalog.sell_price(item)


## Na aba Sell só aparece o que esta loja compra e o jogador tem fora da mão.
func _is_sellable(item: StringName) -> bool:
	return _inventory.sellable_count(item) > 0 and ShopCatalog.buys(shop, item)


func _is_any_pressed(event: InputEvent, actions: Array[StringName]) -> bool:
	return actions.any(func(action: StringName) -> bool: return event.is_action_pressed(action))


func _say(line: ShopCatalog.Line) -> void:
	var clip: AudioStream = ShopCatalog.voice_of(shop, line)

	if clip == null:
		return

	_voice.stream = clip
	_voice.play()


func _play(sound: AudioStream) -> void:
	_sound.stream = sound
	_sound.play()


func _fill_grid(items: Array[StringName]) -> void:
	for card in _grid.get_children():
		_grid.remove_child(card)
		card.queue_free()

	_cards.clear()

	for item in items:
		_add_card(item)


func _add_card(item: StringName) -> void:
	var footer: String = (
		"%d iron" % Temper.cost_of(item).x if mode == Mode.TEMPER else "%d coins" % _price_of(item)
	)
	var card: ItemCard = (
		ItemCard
		. new(
			item,
			_inventory.count_of(item),
			_icons.icon_for(item),
			_inventory.is_equipped(item) and mode != Mode.BUY,
			footer,
			_inventory.count_of(item) if mode == Mode.BUY else 0,
		)
	)

	card.pressed.connect(choose.bind(item))
	card.focus_entered.connect(choose.bind(item))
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

	for tab_mode in MODE_NAMES:
		_add_tab_button(tab_mode)


## Aba do trilho em pílula, como as do inventário, com o nome no lugar do símbolo.
func _add_tab_button(tab_mode: Mode) -> void:
	var button: Button = Button.new()
	var top: float = RAIL_TOP + RAIL_STEP * _tab_buttons.size()
	var pill: StyleBoxFlat = InventoryStyle.box(InventoryStyle.CREAM, int(TAB_SIZE * 0.5))

	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.text = MODE_NAMES[tab_mode]
	button.add_theme_font_override(&"font", InventoryStyle.font(900))
	button.add_theme_font_size_override(&"font_size", 22)
	button.add_theme_color_override(&"font_color", InventoryStyle.BEIGE)
	button.add_theme_color_override(&"font_hover_color", InventoryStyle.CREAM)
	button.add_theme_color_override(&"font_pressed_color", InventoryStyle.CREAM_TEXT)
	button.add_theme_color_override(&"font_hover_pressed_color", InventoryStyle.CREAM_TEXT)
	button.add_theme_stylebox_override(&"normal", InventoryStyle.box(Color(1, 1, 1, 0.08), 38))
	button.add_theme_stylebox_override(&"hover", InventoryStyle.box(Color(1, 1, 1, 0.18), 38))
	button.add_theme_stylebox_override(&"pressed", pill)
	button.add_theme_stylebox_override(&"hover_pressed", pill)
	button.position = Vector2(RAIL_RECT.position.x + 12.0, top)
	button.size = Vector2(TAB_SIZE, TAB_SIZE)
	button.pressed.connect(show_mode.bind(tab_mode))
	_root.add_child(button)
	_tab_buttons[tab_mode] = button


func _build_empty_text() -> void:
	var grid_width: float = GRID_COLUMNS * ItemCard.CARD_SIZE.x + (GRID_COLUMNS - 1) * GRID_GAP

	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.position = Vector2(GRID_ORIGIN.x, 400.0)
	_empty.size = Vector2(grid_width, 160.0)
	_empty.visible = false
	_root.add_child(_empty)


func _build_top() -> void:
	var close_button: Button = Button.new()
	var ring: StyleBoxFlat = InventoryStyle.box(InventoryStyle.CREAM, 34)

	ring.border_color = Color(InventoryStyle.CREAM_TEXT, 0.6)
	ring.set_border_width_all(4)
	_title.position = Vector2(186.0, 40.0)
	_root.add_child(_title)
	_coins = InventoryStyle.add_coin_badge(_root, Vector2(1500.0, 46.0))
	close_button.text = "X"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.add_theme_font_override(&"font", InventoryStyle.font(900))
	close_button.add_theme_font_size_override(&"font_size", 30)
	close_button.add_theme_color_override(&"font_color", InventoryStyle.CREAM_TEXT)
	close_button.add_theme_color_override(&"font_hover_color", InventoryStyle.CREAM_TEXT)
	close_button.add_theme_stylebox_override(&"normal", ring)
	close_button.add_theme_stylebox_override(&"hover", ring)
	close_button.add_theme_stylebox_override(&"pressed", ring)
	close_button.position = Vector2(1800.0, 30.0)
	close_button.size = Vector2(64.0, 64.0)
	close_button.pressed.connect(close)
	_root.add_child(close_button)


func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var scale: float = screen.y / REFERENCE_SIZE.y

	_root.scale = Vector2(scale, scale)
	_root.position = Vector2((screen.x - REFERENCE_SIZE.x * scale) * 0.5, 0.0)
