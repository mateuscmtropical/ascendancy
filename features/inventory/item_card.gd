class_name ItemCard
extends Button
## Um cartão da grade: degradê da raridade com o canto de baixo à direita arredondado, o ícone, as
## estrelas com o nome da raridade e o rodapé creme com a quantidade. Mouse em cima: contorno branco
## fino; escolhido:
## contorno branco cheio com brilho. Aceita o foco do teclado (as setas andam pela grade). Equipado,
## leva a faixa "Equipped" no alto; duplo clique ou Enter/A pedem equipar ou desequipar. Na loja, o
## rodapé mostra o preço no lugar do nome (footer_text) e, na aba de compra, a faixa azul
## "Owned xN" (owned_count) no lugar de "Equipped". The footer names the item, with how many of it
## are in the bag ("Bread x28"; no number for one), in up to two lines that never cut a word. A
## piece that came in and was not looked at yet (mark_new) carries a gold "New" tag in the top right
## corner, as in Genshin.

signal equip_requested(item: StringName)
## O mouse entrou no cartão.
signal hovered

const CARD_SIZE: Vector2 = Vector2(150.0, 184.0)
const FOOTER_HEIGHT: float = 50.0
const FOOTER_MARGIN: float = 4.0
const PRICE_FONT_SIZE: int = 22
const NAME_FONT_SIZE: int = 16
const RARITY_FONT_SIZE: int = 15
## Five stars and "Legendary" fit side by side, clear of the round corner.
const STAR_HEIGHT: float = 12.0
const ART_CORNER: int = 34
const EQUIPPED_TEXT: String = "Equipped"
const EQUIPPED_GREEN: Color = Color("2f8f5b")
const OWNED_TEXT: String = "Owned x%d"
const OWNED_BLUE: Color = Color("3b5b8f")
const TAG_HEIGHT: float = 28.0
const NEW_TEXT: String = "New"
const NEW_GOLD: Color = Color("e8b64c")
const NEW_INK: Color = Color("4a2f0c")
const COUNT_TEXT: String = "x%d"
const LOCKED_TEXT: String = "Locked"
const LOCKED_INK: Color = Color("2f3644")
const TAG_CHAR_WIDTH: float = 11.0
const EQUIP_ACTION: StringName = &"ui_accept"

static var _focus_style: StyleBoxEmpty
static var _normal_style: StyleBoxFlat
static var _hover_style: StyleBoxFlat
static var _art_style: StyleBoxFlat
static var _outline_style: StyleBoxFlat
static var _hover_outline_style: StyleBoxFlat
static var _equipped_tag_style: StyleBoxFlat
static var _owned_tag_style: StyleBoxFlat
static var _locked_tag_style: StyleBoxFlat
static var _new_tag_style: StyleBoxFlat

var item: StringName
var equipped: bool = false
## O texto da faixa do canto ("Equipped", "Owned x2"); vazio, sem faixa.
var tag_text: String = ""

var _art: Panel = Panel.new()
var _picture: TextureRect = TextureRect.new()
var _shade: TextureRect = TextureRect.new()
var _stars: StarRow = StarRow.new(RARITY_FONT_SIZE, true)
var _footer: Label
var _is_price_footer: bool = false
var _outline: Panel = Panel.new()
var _hover_outline: Panel = Panel.new()
var _corner_panel: Panel
var _corner_label: Label
var _locked_tag: Label
var _new_tag_panel: Panel


func _init(
	card_item: StringName,
	count: int,
	icon_texture: Texture2D,
	is_equipped: bool = false,
	footer_text: String = "",
	owned_count: int = 0,
) -> void:
	_ensure_styles()
	custom_minimum_size = CARD_SIZE
	focus_mode = Control.FOCUS_ALL
	add_theme_stylebox_override(&"focus", _focus_style)
	add_theme_stylebox_override(&"normal", _normal_style)
	add_theme_stylebox_override(&"hover", _hover_style)
	add_theme_stylebox_override(&"pressed", _normal_style)

	_art.add_theme_stylebox_override(&"panel", _art_style)
	_art.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.position = Vector2.ZERO
	_art.size = Vector2(CARD_SIZE.x, CARD_SIZE.y - FOOTER_HEIGHT)
	add_child(_art)

	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art.add_child(_shade)

	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.position = Vector2(8.0, 4.0)
	_picture.size = Vector2(CARD_SIZE.x - 16.0, CARD_SIZE.y - FOOTER_HEIGHT - 32.0)
	_art.add_child(_picture)

	_stars.position = Vector2(0.0, CARD_SIZE.y - FOOTER_HEIGHT - 26.0)
	_stars.size = Vector2(CARD_SIZE.x, STAR_HEIGHT)
	_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(_stars)

	_footer = InventoryStyle.label("", NAME_FONT_SIZE, InventoryStyle.CREAM_TEXT, 800)
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD
	_footer.add_theme_constant_override(&"line_spacing", -2)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_footer.position = Vector2(FOOTER_MARGIN, CARD_SIZE.y - FOOTER_HEIGHT)
	_footer.size = Vector2(CARD_SIZE.x - FOOTER_MARGIN * 2.0, FOOTER_HEIGHT)
	add_child(_footer)

	_outline.add_theme_stylebox_override(&"panel", _outline_style)
	_outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outline.visible = false
	add_child(_outline)

	_hover_outline.add_theme_stylebox_override(&"panel", _hover_outline_style)
	_hover_outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hover_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_outline.visible = false
	add_child(_hover_outline)
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	configure(card_item, count, icon_texture, is_equipped, footer_text, owned_count)


## Updates an existing card in place so tab refreshes and shop updates reuse nodes.
func configure(
	card_item: StringName,
	count: int,
	icon_texture: Texture2D,
	is_equipped: bool = false,
	footer_text: String = "",
	owned_count: int = 0,
) -> void:
	var info: Dictionary = ItemCatalog.info(card_item)
	var rarity: int = info["rarity"]
	var is_price: bool = not footer_text.is_empty()

	item = card_item
	equipped = is_equipped
	tag_text = _tag_for(is_equipped, owned_count)
	_shade.texture = InventoryStyle.gradient(rarity)
	_picture.texture = icon_texture
	_stars.rarity = rarity
	_update_corner_tag()

	if is_price != _is_price_footer:
		_is_price_footer = is_price
		_footer.add_theme_font_size_override(
			&"font_size", PRICE_FONT_SIZE if is_price else NAME_FONT_SIZE
		)

	_footer.text = footer_text if is_price else name_text(card_item, count)
	_outline.visible = false
	_hover_outline.visible = false
	clear_new()
	set_locked(false)


## Enter/A equipam ou desequipam o cartão escolhido; o duplo clique do mouse faz o mesmo.
func _gui_input(event: InputEvent) -> void:
	var is_double_click: bool = (
		event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and event.double_click
	)

	if is_double_click or event.is_action_pressed(EQUIP_ACTION):
		equip_requested.emit(item)


## The footer in the bag: the item's name, then how many ("Bread x28").
static func name_text(card_item: StringName, count: int) -> String:
	return ("%s %s" % [ItemCatalog.info(card_item)["name"], count_text(count)]).strip_edges()


## How many are in the bag: "x28", nothing for a single one.
static func count_text(count: int) -> String:
	return COUNT_TEXT % count if count > 1 else ""


func footer() -> Label:
	return _footer


func set_chosen(is_chosen: bool) -> void:
	_outline.visible = is_chosen


func is_chosen() -> bool:
	return _outline.visible


func _set_hovered(is_hovered: bool) -> void:
	_hover_outline.visible = is_hovered

	if is_hovered:
		hovered.emit()


## O texto da faixa: "Equipped" (verde) vem primeiro; senão "Owned xN" (azul), se tem; senão vazio.
static func _tag_for(is_equipped: bool, owned_count: int) -> String:
	if is_equipped:
		return EQUIPPED_TEXT

	return OWNED_TEXT % owned_count if owned_count > 0 else ""


## A faixa no canto de cima à esquerda do cartão, verde se equipado e azul se só tem.
func _update_corner_tag() -> void:
	if tag_text.is_empty():
		if _corner_panel != null:
			_corner_panel.visible = false

		return

	if _corner_panel == null:
		_corner_panel = Panel.new()
		_corner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_corner_label = InventoryStyle.label("", 18, Color.WHITE, 800)
		_corner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_corner_panel.add_child(_corner_label)
		_art.add_child(_corner_panel)

	var width: float = maxf(98.0, TAG_CHAR_WIDTH * tag_text.length() + 20.0)

	_corner_panel.add_theme_stylebox_override(
		&"panel", _equipped_tag_style if equipped else _owned_tag_style
	)
	_corner_panel.size = Vector2(width, TAG_HEIGHT)
	_corner_label.text = tag_text
	_corner_label.position = Vector2(10.0, 0.0)
	_corner_label.size = Vector2(width - 20.0, TAG_HEIGHT)
	_corner_panel.visible = true


## A locked piece (ItemMarks.toggle_lock) shows a dark "Locked" tag over its stars.
func set_locked(is_locked: bool) -> void:
	if not is_locked:
		if _locked_tag != null:
			_locked_tag.visible = false

		return

	if _locked_tag == null:
		_locked_tag = InventoryStyle.label(LOCKED_TEXT, 16, InventoryStyle.CREAM, 900)
		_locked_tag.name = &"LockedTag"
		_locked_tag.add_theme_stylebox_override(&"normal", _locked_tag_style)
		_locked_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_locked_tag.position = Vector2(6.0, CARD_SIZE.y - FOOTER_HEIGHT - 58.0)
		add_child(_locked_tag)

	_locked_tag.visible = true


func is_locked_shown() -> bool:
	return _locked_tag != null and _locked_tag.visible


## Puts the gold "New" tag in the top right corner (a piece not looked at yet).
func mark_new() -> void:
	if _new_tag_panel == null:
		_new_tag_panel = _new_tag()
		add_child(_new_tag_panel)

	_new_tag_panel.visible = true


## The player looked at the piece: the "New" tag goes.
func clear_new() -> void:
	if _new_tag_panel != null:
		_new_tag_panel.visible = false


func is_new_shown() -> bool:
	return _new_tag_panel != null and _new_tag_panel.visible


func _new_tag() -> Panel:
	var tag: Panel = Panel.new()
	var label: Label = InventoryStyle.label(NEW_TEXT, 18, NEW_INK, 900)
	var width: float = 56.0

	tag.name = &"NewTag"
	tag.add_theme_stylebox_override(&"panel", _new_tag_style)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.position = Vector2(CARD_SIZE.x - width, 0.0)
	tag.size = Vector2(width, TAG_HEIGHT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = tag.size
	tag.add_child(label)

	return tag


static func _ensure_styles() -> void:
	if _focus_style != null:
		return

	_focus_style = StyleBoxEmpty.new()
	_normal_style = InventoryStyle.box(InventoryStyle.CREAM, 8)
	_hover_style = InventoryStyle.box(InventoryStyle.CREAM.lightened(0.3), 8)
	_art_style = InventoryStyle.box(Color.WHITE, 8)
	_art_style.corner_radius_bottom_right = ART_CORNER
	_art_style.corner_radius_bottom_left = 0
	_outline_style = InventoryStyle.box(Color.TRANSPARENT, 10)
	_outline_style.draw_center = false
	_outline_style.set_border_width_all(3)
	_outline_style.border_color = Color.WHITE
	_outline_style.shadow_color = Color(1.0, 1.0, 1.0, 0.45)
	_outline_style.shadow_size = 8
	_outline_style.set_expand_margin_all(3.0)
	_hover_outline_style = InventoryStyle.box(Color.TRANSPARENT, 10)
	_hover_outline_style.draw_center = false
	_hover_outline_style.set_border_width_all(2)
	_hover_outline_style.border_color = Color(1.0, 1.0, 1.0, 0.7)
	_hover_outline_style.set_expand_margin_all(2.0)
	_equipped_tag_style = InventoryStyle.box(EQUIPPED_GREEN, 8)
	_equipped_tag_style.corner_radius_top_left = 0
	_equipped_tag_style.corner_radius_bottom_right = 12
	_owned_tag_style = InventoryStyle.box(OWNED_BLUE, 8)
	_owned_tag_style.corner_radius_top_left = 0
	_owned_tag_style.corner_radius_bottom_right = 12
	_locked_tag_style = InventoryStyle.box(LOCKED_INK, 8)
	_locked_tag_style.content_margin_left = 8.0
	_locked_tag_style.content_margin_right = 8.0
	_new_tag_style = InventoryStyle.box(NEW_GOLD, 8)
	_new_tag_style.corner_radius_top_right = 0
	_new_tag_style.corner_radius_bottom_left = 12
