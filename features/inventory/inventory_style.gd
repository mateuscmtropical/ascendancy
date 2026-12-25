class_name InventoryStyle
## Cores e fontes do inventário, tiradas do Genshin: cartão em degradê pela raridade, rodapé creme,
## texto bege dourado no topo e marrom-acinzentado no creme.

const BEIGE: Color = Color("d3bc8e")
const CREAM: Color = Color("ece5d8")
const CREAM_TEXT: Color = Color("495366")
const EQUIPPED_BAND: Color = Color("ffe7bb")
## Moeda dourada do dinheiro (loja e inventário).
const COIN_GOLD: Color = Color("e8b64c")
const NIGHT: Color = Color(0.11, 0.13, 0.19, 0.92)
## A key drawn as a cap: dark rounded box with a gold edge and cream letters.
const KEY_CAP_INK: Color = Color("4a2f0c")
const KEY_CAP_EDGE: Color = Color("e8b64c")
const KEY_HINT_OUTLINE: Color = Color(0.1, 0.07, 0.03, 0.85)
## Degradê do cartão: do canto de cima à esquerda (escuro) ao de baixo à direita (claro).
const DARK_BY_RARITY: Dictionary[int, Color] = {
	1: Color("6a6d74"),
	2: Color("4a6b66"),
	3: Color("566e93"),
	4: Color("5e5789"),
	5: Color("6e4c3a")
}
const LIGHT_BY_RARITY: Dictionary[int, Color] = {
	1: Color("868586"),
	2: Color("519072"),
	3: Color("5392b8"),
	4: Color("9c75b7"),
	5: Color("b27330")
}
const HEADER_BY_RARITY: Dictionary[int, Color] = {
	1: Color("72778b"),
	2: Color("2a8d70"),
	3: Color("4176c2"),
	4: Color("7a59b4"),
	5: Color("bc6932"),
}
const FONT: FontFile = preload("res://art/fonts/Nunito.ttf")

static var _weight_tag: int = -1
static var _fonts: Dictionary[int, FontVariation] = {}
static var _gradients: Dictionary[int, GradientTexture2D] = {}


static func font(weight: int) -> FontVariation:
	var cached: FontVariation = _fonts.get(weight)

	if cached != null:
		return cached

	if _weight_tag == -1:
		_weight_tag = TextServerManager.get_primary_interface().name_to_tag("wght")

	var variation: FontVariation = FontVariation.new()

	variation.base_font = FONT
	variation.variation_opentype = {_weight_tag: weight}
	_fonts[weight] = variation

	return variation


static func gradient(rarity: int) -> GradientTexture2D:
	var cached: GradientTexture2D = _gradients.get(rarity)

	if cached != null:
		return cached

	var ramp: Gradient = Gradient.new()
	var texture: GradientTexture2D = GradientTexture2D.new()

	ramp.set_color(0, DARK_BY_RARITY[rarity])
	ramp.set_color(1, LIGHT_BY_RARITY[rarity])
	texture.gradient = ramp
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(1.0, 1.0)
	_gradients[rarity] = texture

	return texture


static func box(color: Color, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()

	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true

	return style


static func label(text: String, size: int, color: Color, weight: int = 700) -> Label:
	var line: Label = Label.new()

	line.text = text
	line.add_theme_font_override(&"font", font(weight))
	line.add_theme_font_size_override(&"font_size", size)
	line.add_theme_color_override(&"font_color", color)

	return line


## A row: each key drawn as a cap, then the words ("[L] to see what grew"); light ink gets a dark
## outline so it reads over the world.
static func key_hint(keys: Array, words: String, size: int, ink: Color) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var text: Label = label(words, size, ink, 800)

	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", roundi(size * 0.4))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	for key: String in keys:
		row.add_child(key_cap(key, size))

	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_color_override(&"font_outline_color", KEY_HINT_OUTLINE)
	text.add_theme_constant_override(&"outline_size", 8 if ink.get_luminance() > 0.5 else 0)
	row.add_child(text)

	return row


static func key_cap(key: String, size: int) -> Label:
	var cap: Label = label(key, size, CREAM, 900)
	var cap_style: StyleBoxFlat = box(KEY_CAP_INK, 8)

	cap_style.border_color = KEY_CAP_EDGE
	cap_style.set_border_width_all(2)
	cap_style.content_margin_left = size * 0.4
	cap_style.content_margin_right = size * 0.4
	cap.add_theme_stylebox_override(&"normal", cap_style)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	return cap


## A moeda e o texto do dinheiro no topo da tela (loja e inventário); devolve o texto para encher.
static func add_coin_badge(parent: Control, at: Vector2) -> Label:
	var coin: Panel = Panel.new()
	var coin_style: StyleBoxFlat = box(COIN_GOLD, 15)
	var amount: Label = label("", 30, COIN_GOLD, 900)

	coin_style.border_color = Color("fff1c4")
	coin_style.set_border_width_all(3)
	coin.add_theme_stylebox_override(&"panel", coin_style)
	coin.position = at
	coin.size = Vector2(30.0, 30.0)
	parent.add_child(coin)
	amount.position = at + Vector2(44.0, -8.0)
	amount.size = Vector2(240.0, 44.0)
	parent.add_child(amount)

	return amount


## A bar of keys over a dark strip filling rect, each hint [[keys], words] drawn as caps and words.
static func keys_bar(rect: Rect2, hints: Array[Array], size: int, gap: int) -> Panel:
	var shade: Panel = Panel.new()
	var bar: HBoxContainer = HBoxContainer.new()

	shade.add_theme_stylebox_override(&"panel", box(Color(0.0, 0.0, 0.0, 0.35), 0))
	shade.position = rect.position
	shade.size = rect.size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override(&"separation", gap)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(bar)

	for hint in hints:
		bar.add_child(key_hint(hint[0], hint[1], size, CREAM))

	return shade


## The round "X" that closes a screen, at the top right of a 1920 x 1080 layout.
static func close_button(on_press: Callable) -> Button:
	var close: Button = Button.new()
	var ring: StyleBoxFlat = box(CREAM, 34)

	ring.border_color = Color(CREAM_TEXT, 0.6)
	ring.set_border_width_all(4)
	close.text = "X"
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_font_override(&"font", font(900))
	close.add_theme_font_size_override(&"font_size", 30)
	close.add_theme_color_override(&"font_color", CREAM_TEXT)
	close.add_theme_color_override(&"font_hover_color", CREAM_TEXT)

	for state: StringName in [&"normal", &"hover", &"pressed"]:
		close.add_theme_stylebox_override(state, ring)

	close.position = Vector2(1800.0, 30.0)
	close.size = Vector2(64.0, 64.0)
	close.pressed.connect(on_press)

	return close


## The dark rail down the left side that holds the tabs.
static func rail(rect: Rect2) -> Panel:
	var panel: Panel = Panel.new()
	var rail_style: StyleBoxFlat = box(NIGHT, 0)

	rail_style.border_color = Color(BEIGE, 0.35)
	rail_style.border_width_right = 2
	rail_style.border_width_left = 2
	panel.add_theme_stylebox_override(&"panel", rail_style)
	panel.position = rect.position
	panel.size = rect.size

	return panel


## A tab of the rail filling rect: faint until chosen, a cream plate when chosen.
static func rail_tab(rect: Rect2) -> Button:
	var button: Button = Button.new()
	var pill: StyleBoxFlat = box(CREAM, 18)

	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override(&"normal", box(Color(1, 1, 1, 0.06), 18))
	button.add_theme_stylebox_override(&"hover", box(Color(1, 1, 1, 0.16), 18))
	button.add_theme_stylebox_override(&"pressed", pill)
	button.add_theme_stylebox_override(&"hover_pressed", pill)
	button.position = rect.position
	button.size = rect.size

	return button


## Makes button a cream pill with dark words filling rect (the sort button).
static func style_pill(button: Button, rect: Rect2) -> void:
	var pill: StyleBoxFlat = box(CREAM, int(rect.size.y * 0.5))

	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override(&"font", font(800))
	button.add_theme_font_size_override(&"font_size", 24)

	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		button.add_theme_color_override(state, CREAM_TEXT)

	button.add_theme_stylebox_override(&"normal", pill)
	button.add_theme_stylebox_override(&"hover", box(Color.WHITE, int(rect.size.y * 0.5)))
	button.add_theme_stylebox_override(&"pressed", pill)
	button.position = rect.position
	button.size = rect.size


## The blurred world behind a screen, as the first child of layer.
static func add_backdrop(layer: Node, shader: Shader) -> void:
	var backdrop: ColorRect = ColorRect.new()
	var blur: ShaderMaterial = ShaderMaterial.new()

	blur.shader = shader
	backdrop.material = blur
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(backdrop)
	layer.move_child(backdrop, 0)
