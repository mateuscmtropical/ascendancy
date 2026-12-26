class_name StarRow
extends Control
## As estrelas de raridade de um item, douradas com contorno escuro, e ao lado o nome da raridade
## ("Rare", ItemCatalog.RARITY_NAMES), como o Diablo 4 a escreve. Começam na esquerda; centradas, o
## conjunto fica no meio da largura (o cartão).

const GOLD: Color = Color(1.0, 0.8, 0.2)
const OUTLINE: Color = Color(0.45, 0.28, 0.08)
const POINTS: int = 5
## The room between the stars and the word, in shares of the row's height.
const WORD_GAP: float = 0.3
## Quanto o raio da estrela vale entre uma e a seguinte.
const STEP: float = 1.8

var rarity: int = 1:
	set(value):
		if rarity == value and not _word.text.is_empty():
			return

		rarity = value
		_word.text = ItemCatalog.RARITY_NAMES[value]
		_place_word()

var _word: Label
var _is_centered: bool
var _start: float = 0.0


func _init(font_size: int, is_centered: bool) -> void:
	_word = InventoryStyle.label("", font_size, Color.WHITE, 800)
	_word.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.45))
	_word.add_theme_constant_override(&"outline_size", 6)
	_is_centered = is_centered
	add_child(_word)
	resized.connect(_place_word)
	_word.minimum_size_changed.connect(_place_word)


## The word written beside the stars, for the tests.
func word() -> String:
	return _word.text


func _place_word() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return

	var stars: float = size.y * 0.5 * STEP * rarity
	var wanted: Vector2 = _word.get_combined_minimum_size()
	var gap: float = size.y * WORD_GAP
	var row: float = stars + gap + wanted.x

	_start = maxf(0.0, (size.x - row) * 0.5) if _is_centered else 0.0
	_word.position = Vector2(_start + stars + gap, (size.y - wanted.y) * 0.5)
	queue_redraw()


func _draw() -> void:
	var radius: float = size.y * 0.5

	for index in rarity:
		_draw_star(Vector2(_start + radius * (1.0 + STEP * index), radius), radius)


func _draw_star(center: Vector2, radius: float) -> void:
	var outline: PackedVector2Array = PackedVector2Array()

	for corner in POINTS * 2:
		var reach: float = radius if corner % 2 == 0 else radius * 0.45
		var angle: float = -PI * 0.5 + PI * corner / POINTS

		outline.append(center + Vector2.from_angle(angle) * reach)

	draw_colored_polygon(outline, GOLD)
	outline.append(outline[0])
	draw_polyline(outline, OUTLINE, maxf(1.0, radius * 0.12), true)
