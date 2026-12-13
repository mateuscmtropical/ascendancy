class_name InventoryDetail
extends Control
## O painel do item escolhido, à direita: faixa do nome na cor da raridade, área em degradê com o
## tipo, o ícone grande e as estrelas, corpo creme com o texto, o botão de ação (Equip/Unequip
## nas armas, Use nos consumíveis; a loja troca por Buy/Sell com set_action) e, se o herói usa o
## item, a faixa "Equipped". Roupa e arma mostram os status (defesa, força...) no degradê, à
## esquerda do ícone, como o atributo principal no painel do Genshin. A piece not worn shows, in
## place of its text, each stat against the piece worn in its place: green if better, red if worse
## (Elden Ring and Dragon's Dogma 2 show the same before and after on choosing a piece).

signal action_requested(item: StringName)

const PANEL_RECT: Rect2 = Rect2(1246.0, 150.0, 616.0, 780.0)
const HEADER_HEIGHT: float = 72.0
const ART_HEIGHT: float = 300.0
const BAND_HEIGHT: float = 70.0
const HERO_NAME: String = "Hero"
const BUTTON_HEIGHT: float = 64.0
const EQUIP_TEXT_BY_STATE: Dictionary[bool, String] = {false: "Equip", true: "Unequip"}
const USE_TEXT: String = "Use"
const BETTER_INK: Color = Color("2f8a3f")
const WORSE_INK: Color = Color("b0362a")
const INK_BY_SIGN: Dictionary[int, Color] = {
	1: BETTER_INK, -1: WORSE_INK, 0: InventoryStyle.CREAM_TEXT
}
const COMPARE_LINE_HEIGHT: float = 34.0
const COMPARE_HEADING: String = "Against %s"

var _header: Panel = Panel.new()
var _name: Label = InventoryStyle.label("", 38, Color.WHITE, 800)
var _shade: TextureRect = TextureRect.new()
var _type: Label = InventoryStyle.label("", 26, Color(1, 1, 1, 0.9))
var _stats: Label = InventoryStyle.label("", 24, Color.WHITE, 800)
var _picture: TextureRect = TextureRect.new()
var _stars: StarRow = StarRow.new()
var _text: Label = InventoryStyle.label("", 26, InventoryStyle.CREAM_TEXT)
var _amount: Label = InventoryStyle.label("", 26, InventoryStyle.CREAM_TEXT, 800)
var _band: Panel = Panel.new()
var _band_text: Label = InventoryStyle.label("", 28, InventoryStyle.CREAM_TEXT, 800)
var _equip: Button = Button.new()
var _item: StringName = &""
var _compare: VBoxContainer = VBoxContainer.new()


func _ready() -> void:
	var body: Panel = Panel.new()
	var art: Control = Control.new()

	position = PANEL_RECT.position
	size = PANEL_RECT.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_stylebox_override(&"panel", InventoryStyle.box(InventoryStyle.CREAM, 6))
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(body)

	art.position = Vector2(0.0, HEADER_HEIGHT)
	art.size = Vector2(size.x, ART_HEIGHT)
	art.clip_contents = true
	add_child(art)
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.add_child(_shade)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.position = Vector2(size.x - 330.0, -10.0)
	_picture.size = Vector2(320.0, 320.0)
	art.add_child(_picture)
	_type.position = Vector2(30.0, 22.0)
	art.add_child(_type)
	_stats.position = Vector2(30.0, 74.0)
	_stats.size = Vector2(size.x - 360.0, ART_HEIGHT - 140.0)
	_stats.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.35))
	_stats.add_theme_constant_override(&"outline_size", 6)
	art.add_child(_stats)
	_stars.is_centered = false
	_stars.position = Vector2(30.0, ART_HEIGHT - 56.0)
	_stars.size = Vector2(200.0, 34.0)
	art.add_child(_stars)

	_header.position = Vector2.ZERO
	_header.size = Vector2(size.x, HEADER_HEIGHT)
	add_child(_header)
	_name.position = Vector2(30.0, 10.0)
	_header.add_child(_name)

	_amount.position = Vector2(30.0, HEADER_HEIGHT + ART_HEIGHT + 28.0)
	add_child(_amount)
	_text.position = Vector2(30.0, HEADER_HEIGHT + ART_HEIGHT + 76.0)
	_text.size = Vector2(size.x - 60.0, 170.0)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_text)
	_compare.position = _text.position
	_compare.size = Vector2(size.x - 60.0, 170.0)
	_compare.add_theme_constant_override(&"separation", 0)
	_compare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_compare)

	_band.add_theme_stylebox_override(&"panel", InventoryStyle.box(InventoryStyle.EQUIPPED_BAND, 0))
	_band.position = Vector2(0.0, size.y - BAND_HEIGHT)
	_band.size = Vector2(size.x, BAND_HEIGHT)
	add_child(_band)
	_band_text.position = Vector2(30.0, 16.0)
	_band.add_child(_band_text)
	_build_equip_button()


func show_item(
	item: StringName, count: int, icon_texture: Texture2D, is_equipped: bool = false
) -> void:
	var info: Dictionary = ItemCatalog.info(item)

	visible = not info.is_empty()

	if not visible:
		return

	_header.add_theme_stylebox_override(
		&"panel", InventoryStyle.box(InventoryStyle.HEADER_BY_RARITY[info["rarity"]], 0)
	)
	_name.text = info["name"]
	_shade.texture = InventoryStyle.gradient(info["rarity"])
	_type.text = info["type"]
	_stats.text = "\n".join(ItemCatalog.stat_lines(item))
	_picture.texture = icon_texture
	_stars.rarity = info["rarity"]
	_amount.text = "Owned: %d" % count
	_text.text = info["text"]
	_text.visible = true
	_show_compare([], "")
	_item = item
	_band.visible = is_equipped
	_band_text.text = "Equipped: %s" % HERO_NAME
	_equip.disabled = false
	_equip.visible = ItemCatalog.slot_of(item) != ItemCatalog.Slot.NONE
	_equip.text = EQUIP_TEXT_BY_STATE[is_equipped]

	if not ItemCatalog.restores_of(item).is_empty():
		_equip.visible = count > 0
		_equip.text = USE_TEXT


## Puts lines ([text, sign] from ItemCatalog.compare_lines) against the worn piece named worn_name
## in place of the item's text; no lines brings the text back.
func show_compare(lines: Array[Array], worn_name: String) -> void:
	_show_compare(lines, worn_name)
	_text.visible = lines.is_empty()


## The comparison lines shown, one per line, for the tests ("Damage  50  »  60").
func compare_text() -> String:
	var lines: PackedStringArray = []

	for row in _compare.get_children().slice(1):
		lines.append((row as Label).text)

	return "\n".join(lines)


func _show_compare(lines: Array[Array], worn_name: String) -> void:
	for row in _compare.get_children():
		_compare.remove_child(row)
		row.queue_free()

	if lines.is_empty():
		return

	_add_compare_row(COMPARE_HEADING % worn_name, 22, Color(InventoryStyle.CREAM_TEXT, 0.75))

	for line in lines:
		_add_compare_row(line[0], 26, INK_BY_SIGN[line[1]])


func _add_compare_row(text: String, font_size: int, ink: Color) -> void:
	var row: Label = InventoryStyle.label(text, font_size, ink, 800)

	row.custom_minimum_size.y = COMPARE_LINE_HEIGHT
	row.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_compare.add_child(row)


## Troca o botão por outra ação (a loja: "Buy · 30"), apagado quando não dá.
func set_action(text: String, is_enabled: bool) -> void:
	_equip.visible = true
	_equip.text = text
	_equip.disabled = not is_enabled


## A linha em cima do texto ("Owned: 3", na loja também o preço).
func set_amount_text(text: String) -> void:
	_amount.text = text


func action_text() -> String:
	return _equip.text if _equip.visible else ""


func shown_name() -> String:
	return _name.text if visible else ""


## As linhas de status mostradas ("Defense  +30"...), vazio no que não tem.
func stats_text() -> String:
	return _stats.text if visible else ""


## O botão grande acima da faixa: Equipar, ou Desequipar se o item já está equipado.
func _build_equip_button() -> void:
	var pill: StyleBoxFlat = InventoryStyle.box(InventoryStyle.CREAM_TEXT, int(BUTTON_HEIGHT * 0.5))
	var pill_hover: StyleBoxFlat = InventoryStyle.box(
		InventoryStyle.CREAM_TEXT.lightened(0.2), int(BUTTON_HEIGHT * 0.5)
	)
	var pill_disabled: StyleBoxFlat = InventoryStyle.box(
		Color(InventoryStyle.CREAM_TEXT, 0.4), int(BUTTON_HEIGHT * 0.5)
	)

	_equip.focus_mode = Control.FOCUS_NONE
	_equip.add_theme_font_override(&"font", InventoryStyle.font(800))
	_equip.add_theme_font_size_override(&"font_size", 28)
	_equip.add_theme_color_override(&"font_color", Color.WHITE)
	_equip.add_theme_color_override(&"font_hover_color", Color.WHITE)
	_equip.add_theme_color_override(&"font_pressed_color", Color.WHITE)
	_equip.add_theme_stylebox_override(&"normal", pill)
	_equip.add_theme_stylebox_override(&"hover", pill_hover)
	_equip.add_theme_stylebox_override(&"pressed", pill)
	_equip.position = Vector2(30.0, size.y - BAND_HEIGHT - BUTTON_HEIGHT - 16.0)
	_equip.size = Vector2(size.x - 60.0, BUTTON_HEIGHT)
	_equip.add_theme_stylebox_override(&"disabled", pill_disabled)
	_equip.add_theme_color_override(&"font_disabled_color", Color(1.0, 1.0, 1.0, 0.6))
	_equip.pressed.connect(func() -> void: action_requested.emit(_item))
	add_child(_equip)
