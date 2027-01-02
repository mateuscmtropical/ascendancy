class_name RadialDial
extends Control
## A roda em fatias dos consumíveis (QuickUseWheel), e o ponteiro da das magias (SpellDial):
## escurece a tela, desenha as fatias em volta do relógio a partir do topo, cada uma com o símbolo,
## o nome e uma nota (a contagem), e um ponteiro que o mouse empurra. Não lê tecla nem clique: quem
## a usa manda `point` o movimento do mouse, lê `selected_index` e decide o que a fatia faz.

## Quanto o mouse anda (pixels de movimento relativo) até a direção valer, e o teto do ponteiro.
const REFERENCE_HEIGHT: float = 1080.0
const AIM_DEAD_ZONE: float = 24.0
const AIM_REACH: float = 140.0
const DIAL_RADIUS: float = 230.0
const DIAL_HOLE: float = 78.0
const ARC_POINTS: int = 24
const SLICE_GAP: float = 0.04
const DIM_COLOR: Color = Color(0.06, 0.05, 0.1, 0.55)
const LABEL_COLOR: Color = Color(1.0, 0.97, 0.9)
const OUTLINE_COLOR: Color = Color(0.06, 0.05, 0.08, 0.9)
const OUTLINE_SIZE: int = 4
## Lado do símbolo na fatia (px a 1080p); a fatia acesa cresce junto com o raio.
const ICON_SIZE: float = 74.0
## Quanto o símbolo puxa a cor da fatia (0 = o desenho como é, 1 = só a cor da fatia).
const ICON_TINT: float = 0.12
const ICON_DIM_ALPHA: float = 0.85
const ICON_GAP: float = 6.0
const NOTE_GAP: float = 2.0
const MIN_LABEL_SIZE: int = 11
const POINTER_RADIUS: float = 7.0
## Fatia e símbolo do que não se pode usar ficam apagados assim.
const UNAFFORDABLE_ALPHA: float = 0.35
const NOTE_SIZE: int = 16
const NOTE_COLOR: Color = Color(1.0, 0.97, 0.9, 0.85)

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
var label_size: int = 20
var selected_index: int = -1
var aim: Vector2 = Vector2.ZERO


func _ready() -> void:
	# Âncoras E margens: só as âncoras, já na árvore, guardavam o tamanho zero de agora e a roda
	# saía no canto da tela.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func scale_factor() -> float:
	return size.y / REFERENCE_HEIGHT


func _draw() -> void:
	var fit: float = scale_factor()
	var center: Vector2 = size / 2.0
	var hole: float = DIAL_HOLE * fit

	draw_circle(center, (DIAL_RADIUS + 12.0) * fit, DIM_COLOR)

	for index in names.size():
		_draw_slice(center, index, fit)

	if aim.length() >= AIM_DEAD_ZONE:
		draw_circle(
			center + aim.normalized() * (hole - 14.0 * fit), POINTER_RADIUS * fit, LABEL_COLOR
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


## Retângulo do conteúdo (ícone + nome + contagem) de uma fatia em coordenadas de 1080p,
## relativas ao centro da roda.
func slice_content_rect(index: int, is_lit: bool = false) -> Rect2:
	var slice: float = TAU / maxi(names.size(), 1)
	var middle: Vector2 = Vector2.from_angle(-PI / 2.0 + slice * index)
	var growth: float = 1.08 if is_lit else 1.0
	var reach: float = DIAL_RADIUS * growth
	var mid_radius: float = (DIAL_HOLE + reach) * 0.5
	var anchor: Vector2 = middle * mid_radius
	var has_icon: bool = index < icons.size() and icons[index] != null
	var has_note: bool = index < notes.size() and not notes[index].is_empty()
	var icon_side: float = ICON_SIZE * icon_scale * growth if has_icon else 0.0
	var max_width: float = clampf(
		2.0 * mid_radius * sin(minf(slice * 0.5, PI * 0.35)) - 12.0, 96.0, 220.0
	)
	var total_height: float = (
		(icon_side + ICON_GAP if has_icon else 0.0)
		+ float(label_size)
		+ (NOTE_GAP + float(NOTE_SIZE) if has_note else 0.0)
	)

	return Rect2(
		Vector2(anchor.x - max_width * 0.5, anchor.y - total_height * 0.5),
		Vector2(max_width, total_height)
	)


func _draw_slice(center: Vector2, index: int, fit: float) -> void:
	var slice: float = TAU / names.size()
	var start: float = -PI / 2.0 - slice / 2.0 + slice * index + SLICE_GAP
	var end: float = start + slice - SLICE_GAP * 2.0
	var is_lit: bool = index == selected_index
	var growth: float = 1.08 if is_lit else 1.0
	var reach: float = DIAL_RADIUS * growth * fit
	var hole: float = DIAL_HOLE * fit
	var color: Color = colors[index]
	var icon: Texture2D = icons[index] if index < icons.size() else null
	var content: Rect2 = slice_content_rect(index, is_lit)
	var center_x: float = center.x + (content.position.x + content.size.x * 0.5) * fit
	var top_y: float = center.y + content.position.y * fit
	var max_width: float = content.size.x * fit
	var dim: float = 1.0 if is_slice_available(index) else UNAFFORDABLE_ALPHA

	color.a = (0.85 if is_lit else 0.3) * dim
	draw_colored_polygon(_outline(center, start, end, reach, hole), color)

	if icon != null:
		var icon_side: float = ICON_SIZE * icon_scale * growth * fit
		var icon_color: Color = Color.WHITE.lerp(colors[index], ICON_TINT)

		icon_color.a = (1.0 if is_lit else ICON_DIM_ALPHA) * dim
		draw_texture_rect(
			icon,
			Rect2(Vector2(center_x - icon_side * 0.5, top_y), Vector2.ONE * icon_side),
			false,
			icon_color
		)
		top_y += icon_side + ICON_GAP * fit

	var label_height: float = float(label_size) * fit

	_draw_centered(
		names[index],
		Vector2(center_x, top_y + label_height * 0.5),
		LABEL_COLOR,
		maxi(roundi(label_height), 1),
		max_width,
		fit
	)

	if index < notes.size() and not notes[index].is_empty():
		var note_height: float = float(NOTE_SIZE) * fit

		top_y += label_height + NOTE_GAP * fit
		_draw_centered(
			notes[index],
			Vector2(center_x, top_y + note_height * 0.5),
			NOTE_COLOR,
			maxi(roundi(note_height), 1),
			max_width,
			fit
		)


## O contorno da fatia: o arco de fora e, voltando, o do buraco do meio.
func _outline(
	center: Vector2, start: float, end: float, reach: float, hole: float
) -> PackedVector2Array:
	var outline: PackedVector2Array = PackedVector2Array()

	for step in ARC_POINTS + 1:
		outline.append(
			center + Vector2.from_angle(lerpf(start, end, float(step) / ARC_POINTS)) * reach
		)

	for step in ARC_POINTS + 1:
		var angle: float = lerpf(end, start, float(step) / ARC_POINTS)

		outline.append(center + Vector2.from_angle(angle) * hole)

	return outline


func _draw_centered(
	text: String, spot: Vector2, color: Color, font_size: int, max_width: float, fit: float
) -> void:
	var font: Font = ThemeDB.fallback_font
	var min_size: int = maxi(roundi(MIN_LABEL_SIZE * fit), 1)
	var sized: int = font_size
	var outline: int = maxi(roundi(OUTLINE_SIZE * fit), 1)

	while (
		sized > min_size
		and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sized).x > max_width
	):
		sized -= 1

	var origin: Vector2 = Vector2(spot.x - max_width * 0.5, spot.y + sized * 0.35)

	draw_string_outline(
		font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, max_width, sized, outline, OUTLINE_COLOR
	)
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, max_width, sized, color)
