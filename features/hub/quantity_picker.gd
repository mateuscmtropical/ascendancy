class_name QuantityPicker
extends HBoxContainer
## Quantos comprar ou vender de uma vez: − e + de um em um, Max vai ao máximo, e o número nunca
## sai de 1 até o limite (o que as moedas pagam na compra, o que o jogador tem fora da mão na
## venda). Avisa a loja a cada troca, para o botão mostrar preço x quantidade = total.

signal changed(quantity: int)

const BUTTON_SIZE: Vector2 = Vector2(64.0, 56.0)
const MAX_SIZE: Vector2 = Vector2(110.0, 56.0)

var quantity: int = 1
var limit: int = 1

var _less: Button = _button("−", BUTTON_SIZE)
var _more: Button = _button("+", BUTTON_SIZE)
var _max: Button = _button("Max", MAX_SIZE)
var _count: Label = InventoryStyle.label("1", 30, InventoryStyle.CREAM_TEXT, 800)


func _ready() -> void:
	add_theme_constant_override(&"separation", 14)
	_count.custom_minimum_size = Vector2(80.0, BUTTON_SIZE.y)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_less.pressed.connect(func() -> void: set_quantity(quantity - 1))
	_more.pressed.connect(func() -> void: set_quantity(quantity + 1))
	_max.pressed.connect(func() -> void: set_quantity(limit))

	for part: Control in [_less, _count, _more, _max]:
		add_child(part)


## O teto novo (ao menos 1) e a quantidade de volta a 1, para outro item ou outra aba.
func reset(new_limit: int) -> void:
	limit = maxi(new_limit, 1)
	set_quantity(1)


func set_quantity(new_quantity: int) -> void:
	quantity = clampi(new_quantity, 1, limit)
	_count.text = str(quantity)
	_less.disabled = quantity <= 1
	_more.disabled = quantity >= limit
	_max.disabled = quantity >= limit
	changed.emit(quantity)


func _button(text: String, button_size: Vector2) -> Button:
	var button: Button = Button.new()
	var radius: int = int(button_size.y * 0.5)

	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = button_size
	button.add_theme_font_override(&"font", InventoryStyle.font(800))
	button.add_theme_font_size_override(&"font_size", 28)
	button.add_theme_color_override(&"font_color", Color.WHITE)
	button.add_theme_color_override(&"font_hover_color", Color.WHITE)
	button.add_theme_color_override(&"font_disabled_color", Color(1.0, 1.0, 1.0, 0.5))
	button.add_theme_stylebox_override(
		&"normal", InventoryStyle.box(InventoryStyle.CREAM_TEXT, radius)
	)
	button.add_theme_stylebox_override(
		&"hover", InventoryStyle.box(InventoryStyle.CREAM_TEXT.lightened(0.2), radius)
	)
	button.add_theme_stylebox_override(
		&"pressed", InventoryStyle.box(InventoryStyle.CREAM_TEXT, radius)
	)
	button.add_theme_stylebox_override(
		&"disabled", InventoryStyle.box(Color(InventoryStyle.CREAM_TEXT, 0.4), radius)
	)

	return button
