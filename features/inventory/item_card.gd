class_name ItemCard
extends Button
## Um cartão da grade: degradê da raridade com o canto de baixo à direita arredondado, o ícone, as
## estrelas e o rodapé creme com a quantidade. Mouse em cima: contorno branco fino; escolhido:
## contorno branco cheio com brilho. Aceita o foco do teclado (as setas andam pela grade). Equipado,
## leva a faixa "Equipped" no alto; duplo clique ou Enter/A pedem equipar ou desequipar. Na loja, o
## rodapé mostra o preço no lugar da quantidade (footer_text).

signal equip_requested(item: StringName)
## O mouse entrou no cartão.
signal hovered

const CARD_SIZE: Vector2 = Vector2(150.0, 184.0)
const FOOTER_HEIGHT: float = 34.0
const ART_CORNER: int = 34
const EQUIPPED_TEXT: String = "Equipped"
const EQUIPPED_GREEN: Color = Color("2f8f5b")
const EQUIP_ACTION: StringName = &"ui_accept"

var item: StringName
var equipped: bool = false

var _outline: Panel = Panel.new()
var _hover_outline: Panel = Panel.new()


func _init(
	card_item: StringName,
	count: int,
	icon_texture: Texture2D,
	is_equipped: bool = false,
	footer_text: String = "",
) -> void:
	var info: Dictionary = ItemCatalog.ITEMS[card_item]
	var art: Panel = Panel.new()
	var picture: TextureRect = TextureRect.new()
	var shade: TextureRect = TextureRect.new()
	var stars: StarRow = StarRow.new()
	var footer: Label = InventoryStyle.label(
		footer_text if footer_text else str(count), 22, InventoryStyle.CREAM_TEXT, 800
	)
	var art_style: StyleBoxFlat = InventoryStyle.box(Color.WHITE, 8)
	var outline_style: StyleBoxFlat = InventoryStyle.box(Color.TRANSPARENT, 10)
	var hover_style: StyleBoxFlat = InventoryStyle.box(Color.TRANSPARENT, 10)

	item = card_item
	equipped = is_equipped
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
	stars.position = Vector2(0.0, CARD_SIZE.y - FOOTER_HEIGHT - 28.0)
	stars.size = Vector2(CARD_SIZE.x, 20.0)
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(stars)

	if is_equipped:
		art.add_child(_equipped_tag())

	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.position = Vector2(0.0, CARD_SIZE.y - FOOTER_HEIGHT)
	footer.size = Vector2(CARD_SIZE.x, FOOTER_HEIGHT)
	footer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(footer)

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


func set_chosen(is_chosen: bool) -> void:
	_outline.visible = is_chosen


func is_chosen() -> bool:
	return _outline.visible


func _set_hovered(is_hovered: bool) -> void:
	_hover_outline.visible = is_hovered

	if is_hovered:
		hovered.emit()


## A faixa verde "Equipado" no canto de cima à esquerda do cartão.
func _equipped_tag() -> Panel:
	var tag: Panel = Panel.new()
	var tag_style: StyleBoxFlat = InventoryStyle.box(EQUIPPED_GREEN, 8)
	var tag_text: Label = InventoryStyle.label(EQUIPPED_TEXT, 18, Color.WHITE, 800)

	tag_style.corner_radius_top_left = 0
	tag_style.corner_radius_bottom_right = 12
	tag.add_theme_stylebox_override(&"panel", tag_style)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.size = Vector2(98.0, 28.0)
	tag_text.position = Vector2(10.0, 0.0)
	tag_text.size = Vector2(78.0, 28.0)
	tag_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_child(tag_text)

	return tag
