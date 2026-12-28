class_name RadialDial
extends Control
## A roda em fatias das duas rodas do jogo (SpellWheel das magias, QuickUseWheel dos consumíveis):
## escurece a tela, desenha as fatias em volta do relógio a partir do topo, cada uma com o símbolo,
## o nome e uma nota (a contagem), e um ponteiro que o mouse empurra. Não lê tecla nem clique: quem
## a usa manda `point` o movimento do mouse, lê `selected_index` e decide o que a fatia faz.

## Quanto o mouse anda (pixels de movimento relativo) até a direção valer, e o teto do ponteiro.
const AIM_DEAD_ZONE: float = 24.0
const AIM_REACH: float = 140.0
const DIAL_RADIUS: float = 230.0
const DIAL_HOLE: float = 78.0
const ARC_POINTS: int = 24
const SLICE_GAP: float = 0.04
const DIM_COLOR: Color = Color(0.06, 0.05, 0.1, 0.55)
const LABEL_COLOR: Color = Color(1.0, 0.97, 0.9)
## Lado do símbolo na fatia (px); a fatia acesa cresce junto com o raio.
const ICON_SIZE: float = 116.0
## Quanto o símbolo puxa a cor da fatia (0 = o desenho como é, 1 = só a cor da fatia).
const ICON_TINT: float = 0.12
const ICON_DIM_ALPHA: float = 0.85
## Símbolo um pouco para dentro do meio da fatia e o nome logo abaixo dele.
const ICON_INWARD: float = 6.0
const LABEL_BELOW_ICON: float = 0.64
const POINTER_RADIUS: float = 7.0
## Fatia e símbolo do que não se pode usar ficam apagados assim.
const UNAFFORDABLE_ALPHA: float = 0.35
const NOTE_COLOR: Color = Color(1.0, 0.97, 0.9, 0.8)

## Uma entrada por fatia, na mesma ordem.
var names: PackedStringArray = []
var colors: PackedColorArray = []
## Símbolo de cada fatia (PNG com alfa); falta = só o nome.
var icons: Array[Texture2D] = []
## Texto pequeno sob o nome ("x3"); vazio ou falta = nada.
var notes: PackedStringArray = []
## Recebe o índice da fatia e diz se ela vale; sem ele, todas valem.
var is_available: Callable = Callable()
var icon_scale: float = 1.0
## Quanto a roda cresce, buraco e fatias (muitas fatias precisam de mais arco), e quanto o símbolo
## sobe para o nome e a nota caberem dentro da fatia (px).
var dial_scale: float = 1.0
var icon_lift: float = 0.0
var label_size: int = 20
var note_size: int = 20
var selected_index: int = -1
var aim: Vector2 = Vector2.ZERO


func _ready() -> void:
	# Âncoras E margens: só as âncoras, já na árvore, guardavam o tamanho zero de agora e a roda
	# saía no canto da tela.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _draw() -> void:
	var center: Vector2 = size / 2.0

	draw_circle(center, DIAL_RADIUS * dial_scale + 12.0, DIM_COLOR)

	for index in names.size():
		_draw_slice(center, index)

	if aim.length() >= AIM_DEAD_ZONE:
		draw_circle(
			center + aim.normalized() * (DIAL_HOLE * dial_scale - 14.0), POINTER_RADIUS, LABEL_COLOR
		)


## Fatia apontada (topo = 0, em volta do relógio) numa roda de count fatias, ou -1 perto do meio.
static func index_at(pointer: Vector2, count: int) -> int:
	if count <= 0 or pointer.length() < AIM_DEAD_ZONE:
		return -1

	var slice: float = TAU / count
	var clockwise_from_top: float = fposmod(pointer.angle() + PI / 2.0 + slice / 2.0, TAU)

	return int(clockwise_from_top / slice) % count


## Movimento do mouse com a roda aberta: empurra o ponteiro e acende a fatia daquele lado.
func point(relative: Vector2) -> void:
	aim = (aim + relative).limit_length(AIM_REACH)
	selected_index = index_at(aim, names.size())
	queue_redraw()


## Ponteiro de volta ao meio, nada aceso.
func reset() -> void:
	aim = Vector2.ZERO
	selected_index = -1
	queue_redraw()


## Fatia ou símbolo da fatia valem agora.
func is_slice_available(index: int) -> bool:
	return not is_available.is_valid() or is_available.call(index)


func _draw_slice(center: Vector2, index: int) -> void:
	var slice: float = TAU / names.size()
	var start: float = -PI / 2.0 - slice / 2.0 + slice * index + SLICE_GAP
	var end: float = start + slice - SLICE_GAP * 2.0
	var is_lit: bool = index == selected_index
	var growth: float = 1.08 if is_lit else 1.0
	var reach: float = DIAL_RADIUS * dial_scale * growth
	var color: Color = colors[index]
	var middle: Vector2 = Vector2.from_angle((start + end) / 2.0)
	var icon: Texture2D = icons[index] if index < icons.size() else null
	var icon_side: float = ICON_SIZE * icon_scale * growth
	var inward: float = (DIAL_HOLE * dial_scale + reach) / 2.0 - ICON_INWARD
	var slice_middle: Vector2 = center + middle * inward + Vector2.UP * icon_lift
	var label_spot: Vector2 = slice_middle
	var dim: float = 1.0 if is_slice_available(index) else UNAFFORDABLE_ALPHA

	color.a = (0.85 if is_lit else 0.3) * dim
	draw_colored_polygon(_outline(center, start, end, reach), color)

	if icon != null:
		var icon_color: Color = Color.WHITE.lerp(colors[index], ICON_TINT)

		icon_color.a = (1.0 if is_lit else ICON_DIM_ALPHA) * dim
		label_spot.y += icon_side * LABEL_BELOW_ICON
		draw_texture_rect(
			icon,
			Rect2(slice_middle - Vector2.ONE * icon_side / 2.0, Vector2.ONE * icon_side),
			false,
			icon_color
		)

	_draw_centered(names[index], label_spot, LABEL_COLOR, label_size)

	if index < notes.size() and not notes[index].is_empty():
		label_spot.y += (label_size + note_size) / 2.0 + 2.0
		_draw_centered(notes[index], label_spot, NOTE_COLOR, note_size)


## O contorno da fatia: o arco de fora e, voltando, o do buraco do meio.
func _outline(center: Vector2, start: float, end: float, reach: float) -> PackedVector2Array:
	var outline: PackedVector2Array = PackedVector2Array()

	for step in ARC_POINTS + 1:
		outline.append(
			center + Vector2.from_angle(lerpf(start, end, float(step) / ARC_POINTS)) * reach
		)

	for step in ARC_POINTS + 1:
		var angle: float = lerpf(end, start, float(step) / ARC_POINTS)

		outline.append(center + Vector2.from_angle(angle) * DIAL_HOLE * dial_scale)

	return outline


func _draw_centered(text: String, spot: Vector2, color: Color, font_size: int) -> void:
	var font: Font = ThemeDB.fallback_font
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x

	draw_string(
		font,
		spot + Vector2(-width / 2.0, font_size / 3.0),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		color
	)
