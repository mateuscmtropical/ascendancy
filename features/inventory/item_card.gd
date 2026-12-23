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

var item: StringName
var equipped: bool = false
## O texto da faixa do canto ("Equipped", "Owned x2"); vazio, sem faixa.
var tag_text: String = ""

var _footer: Label
var _outline: Panel = Panel.new()
var _hover_outline: Panel = Panel.new()


func _init(
	card_item: StringName,
	count: int,
	icon_texture: Texture2D,
	is_equipped: bool = false,
	footer_text: String = "",
	owned_count: int = 0,
) -> void:
	var info: Dictionary = ItemCatalog.info(card_item)
	var art: Panel = Panel.new()
	var picture: TextureRect = TextureRect.new()
	var shade: TextureRect = TextureRect.new()
	var stars: StarRow = StarRow.new(RARITY_FONT_SIZE, true)
	var art_style: StyleBoxFlat = InventoryStyle.box(Color.WHITE, 8)
	var outline_style: StyleBoxFlat = InventoryStyle.box(Color.TRANSPARENT, 10)
	var hover_style: StyleBoxFlat = InventoryStyle.box(Color.TRANSPARENT, 10)

	item = card_item
	equipped = is_equipped
	tag_text = _tag_for(is_equipped, owned_count)
	custom_minimum_size = CARD_SIZE
	focus_mode = Control.FOCUS_ALL
	add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	add_theme_stylebox_override(&"normal", InventoryStyle.box(InventoryStyle.CREAM, 8))
	add_theme_stylebox_override(
		&"hover", InventoryStyle.box(InventoryStyle.CREAM.lightened(0.3), 8)
	)
	add_theme_stylebox_override(&"pressed", InventoryStyle.box(InventoryStyle.CREAM, 8))

	art_style.corner_radius_bottom_right = ART_CORNER
	art_style.corner_radius_bottom_left = 0
	art.add_theme_stylebox_override(&"panel", art_style)
	art.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = Vector2.ZERO
	art.size = Vector2(CARD_SIZE.x, CARD_SIZE.y - FOOTER_HEIGHT)
	add_child(art)

	shade.texture = InventoryStyle.gradient(info["rarity"])
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.add_child(shade)

	picture.texture = icon_texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.position = Vector2(8.0, 4.0)
	picture.size = Vector2(CARD_SIZE.x - 16.0, CARD_SIZE.y - FOOTER_HEIGHT - 32.0)
	art.add_child(picture)

	stars.rarity = info["rarity"]
	stars.position = Vector2(0.0, CARD_SIZE.y - FOOTER_HEIGHT - 26.0)
	stars.size = Vector2(CARD_SIZE.x, STAR_HEIGHT)
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(stars)

	if not tag_text.is_empty():
		art.add_child(_corner_tag())

	_footer = InventoryStyle.label(
		footer_text if footer_text else name_text(card_item, count),
		PRICE_FONT_SIZE if footer_text else NAME_FONT_SIZE,
		InventoryStyle.CREAM_TEXT,
		800
	)
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD
	_footer.add_theme_constant_override(&"line_spacing", -2)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_footer.position = Vector2(FOOTER_MARGIN, CARD_SIZE.y - FOOTER_HEIGHT)
	_footer.size = Vector2(CARD_SIZE.x - FOOTER_MARGIN * 2.0, FOOTER_HEIGHT)
	add_child(_footer)

	outline_style.draw_center = false
	outline_style.set_border_width_all(3)
	outline_style.border_color = Color.WHITE
	outline_style.shadow_color = Color(1.0, 1.0, 1.0, 0.45)
	outline_style.shadow_size = 8
	outline_style.set_expand_margin_all(3.0)
	_outline.add_theme_stylebox_override(&"panel", outline_style)
	_outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outline.visible = false
	add_child(_outline)

	hover_style.draw_center = false
	hover_style.set_border_width_all(2)
	hover_style.border_color = Color(1.0, 1.0, 1.0, 0.7)
	hover_style.set_expand_margin_all(2.0)
	_hover_outline.add_theme_stylebox_override(&"panel", hover_style)
	_hover_outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hover_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_outline.visible = false
	add_child(_hover_outline)
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))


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
func _corner_tag() -> Panel:
	var tag: Panel = Panel.new()
	var color: Color = EQUIPPED_GREEN if equipped else OWNED_BLUE
	var tag_style: StyleBoxFlat = InventoryStyle.box(color, 8)
	var label: Label = InventoryStyle.label(tag_text, 18, Color.WHITE, 800)
	var width: float = maxf(98.0, TAG_CHAR_WIDTH * tag_text.length() + 20.0)

	tag_style.corner_radius_top_left = 0
	tag_style.corner_radius_bottom_right = 12
	tag.add_theme_stylebox_override(&"panel", tag_style)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.size = Vector2(width, TAG_HEIGHT)
	label.position = Vector2(10.0, 0.0)
	label.size = Vector2(width - 20.0, TAG_HEIGHT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_child(label)

	return tag


## A locked piece (ItemMarks.toggle_lock) shows a dark "Locked" tag over its stars.
func set_locked(is_locked: bool) -> void:
	var old: Node = get_node_or_null(^"LockedTag")

	if old != null:
		old.queue_free()

	if not is_locked:
		return

	var tag: Label = InventoryStyle.label(LOCKED_TEXT, 16, InventoryStyle.CREAM, 900)
	var tag_style: StyleBoxFlat = InventoryStyle.box(LOCKED_INK, 8)

	tag_style.content_margin_left = 8.0
	tag_style.content_margin_right = 8.0
	tag.name = &"LockedTag"
	tag.add_theme_stylebox_override(&"normal", tag_style)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.position = Vector2(6.0, CARD_SIZE.y - FOOTER_HEIGHT - 58.0)
	add_child(tag)


func is_locked_shown() -> bool:
	return has_node(^"LockedTag") and not get_node(^"LockedTag").is_queued_for_deletion()


## Puts the gold "New" tag in the top right corner (a piece not looked at yet).
func mark_new() -> void:
	add_child(_new_tag())


## The player looked at the piece: the "New" tag goes.
func clear_new() -> void:
	var tag: Node = get_node_or_null(^"NewTag")

	if tag != null:
		remove_child(tag)
		tag.queue_free()


func is_new_shown() -> bool:
	return has_node(^"NewTag")


func _new_tag() -> Panel:
	var tag: Panel = Panel.new()
	var tag_style: StyleBoxFlat = InventoryStyle.box(NEW_GOLD, 8)
	var label: Label = InventoryStyle.label(NEW_TEXT, 18, NEW_INK, 900)
	var width: float = 56.0

	tag_style.corner_radius_top_right = 0
	tag_style.corner_radius_bottom_left = 12
	tag.name = &"NewTag"
	tag.add_theme_stylebox_override(&"panel", tag_style)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.position = Vector2(CARD_SIZE.x - width, 0.0)
	tag.size = Vector2(width, TAG_HEIGHT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = tag.size
	tag.add_child(label)

	return tag
