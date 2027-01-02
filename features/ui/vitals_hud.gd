class_name VitalsHud
extends CanvasLayer
## Barras do jogador no jeito do Genshin Impact (a referência de estilo do dono): vida numa barra
## fina em cápsula no canto de cima à esquerda (pedido do dono), com o nível em cima do começo dela
## e "atual/máximo" em cima do fim; a mana numa barra mais fina logo abaixo e o XP num fio
## dourado. A estamina é um anel verde ao lado do personagem que só aparece quando gasta e some
## quando enche (cansada, pisca em vermelho). O que
## acabou de sair da vida fica um instante claro antes de encolher. Só lê o Vitals e o
## PlayerCombat (nada de cópia dos números aqui). Medidas em pixels de uma tela de 1080 de altura.

const REFERENCE_HEIGHT: float = 1080.0
const FONT: FontFile = preload("res://art/fonts/Nunito.ttf")
const FONT_WEIGHT: int = 800
## Sizes read from a sofa at 1080p (Claude's numbers, the owner did not pick them).
const TEXT_SIZE: int = 22
const TEXT_OUTLINE: int = 7
const TEXT_COLOR: Color = Color(1.0, 1.0, 1.0)
const TEXT_OUTLINE_COLOR: Color = Color(0.1, 0.09, 0.14, 0.85)
const LEVEL_COLOR: Color = Color(0.97, 0.9, 0.74)
## Largura de cada barra no começo do jogo. Ela se alonga com o máximo da própria barra, como no
## Elden Ring, até o meio da tela com nível e atributo no topo. Pedido do dono em 20/12, pois a
## mana crescia com a vida e as duas passavam da tela. Larguras escolhidas pelo Claude.
const START_WIDTH_BY_POOL: Dictionary[Vitals.Pool, float] = {
	Vitals.Pool.HEALTH: 200.0,
	Vitals.Pool.MANA: 130.0,
}
const STAT_BY_POOL: Dictionary[Vitals.Pool, HeroAttributes.Stat] = {
	Vitals.Pool.HEALTH: HeroAttributes.Stat.HEALTH,
	Vitals.Pool.MANA: HeroAttributes.Stat.MANA,
}
const MOST_OF_SCREEN: float = 0.5
const XP_WIDTH: float = 200.0
const HEALTH_HEIGHT: float = 11.0
## Distância do canto de cima à esquerda da tela até a barra (o texto vai em cima dela).
const CORNER_MARGIN: Vector2 = Vector2(48.0, 52.0)
const MANA_HEIGHT: float = 6.0
const XP_HEIGHT: float = 2.0
const BAR_GAP: float = 4.0
const TEXT_LIFT: float = 6.0
const FRAME_COLOR: Color = Color(0.07, 0.07, 0.11, 0.6)
const FRAME_BORDER_COLOR: Color = Color(1.0, 0.97, 0.9, 0.35)
const FRAME_BORDER: float = 1.5
## Cor do corpo e do brilho de cima de cada barra (uma cápsula de vidro). A vida do herói é verde,
## como a do personagem no Genshin (lá o vermelho é a barra dos inimigos).
const FILL_BY_POOL: Dictionary[Vitals.Pool, Color] = {
	Vitals.Pool.HEALTH: Color(0.47, 0.78, 0.2),
	Vitals.Pool.MANA: Color(0.18, 0.42, 0.92),
}
const SHINE_BY_POOL: Dictionary[Vitals.Pool, Color] = {
	Vitals.Pool.HEALTH: Color(0.82, 1.0, 0.55, 0.55),
	Vitals.Pool.MANA: Color(0.55, 0.8, 1.0, 0.55),
}
const XP_COLOR: Color = Color(0.98, 0.8, 0.36, 0.9)
## "current / needed XP" under the end of the XP thread, a little smaller than the health numbers.
const XP_TEXT_SIZE: int = 20
const XP_TEXT_DROP: float = 21.0
const SHINE_SHARE: float = 0.45
const TRAIL_COLOR: Color = Color(1.0, 0.95, 0.85, 0.85)
## O rastro claro espera isto e depois encolhe a esta parte da barra por segundo.
const TRAIL_HOLD_SECONDS: float = 0.4
const TRAIL_SHRINK_PER_SECOND: float = 0.8
## Anel da estamina: centro em relação ao meio da tela, raio, grossura, quanto fica cheio antes de
## sumir e quanto leva para sumir.
const STAMINA_OFFSET: Vector2 = Vector2(120.0, -20.0)
const STAMINA_RADIUS: float = 22.0
const STAMINA_THICKNESS: float = 7.0
const STAMINA_COLOR: Color = Color(0.5, 0.92, 0.38)
const STAMINA_TIRED_COLOR: Color = Color(1.0, 0.33, 0.28)
const STAMINA_TRACK_COLOR: Color = Color(0.07, 0.07, 0.11, 0.5)
const STAMINA_FULL_HOLD_SECONDS: float = 0.8
const STAMINA_FADE_SECONDS: float = 0.5
const TIRED_BLINK_PER_SECOND: float = 3.0
const RING_POINTS: int = 48
## Pontos de cada meia-volta da ponta da cápsula.
const CAP_POINTS: int = 10

@export var vitals: Vitals
@export var combat: PlayerCombat

static var _right_cap: PackedVector2Array = _cap_directions(-PI * 0.5)
static var _left_cap: PackedVector2Array = _cap_directions(PI * 0.5)

var _bars: Control = Control.new()
## O anel de estamina fica num controle à parte: gastar estamina não redesenha barras nem textos.
var _ring: Control = Control.new()
var _font: FontVariation = FontVariation.new()
var _health_trail: float = 1.0
var _health_hold: float = 0.0
var _stamina_full_seconds: float = 0.0
var _seconds: float = 0.0
var _drawn_bars_size: Vector2 = Vector2(-1.0, -1.0)
var _drawn_health: float = -1.0
var _drawn_health_max: float = -1.0
var _drawn_health_trail: float = -1.0
var _drawn_mana: float = -1.0
var _drawn_mana_max: float = -1.0
var _drawn_xp: float = -1.0
var _drawn_level: int = -1
var _drawn_ring_size: Vector2 = Vector2(-1.0, -1.0)
var _drawn_ring_opacity: float = 0.0
var _drawn_stamina_share: float = -1.0
var _drawn_stamina_tired_blink: bool = false
var _bars_redraw_requests: int = 0
var _stamina_redraw_requests: int = 0


func _ready() -> void:
	var weight_tag: int = TextServerManager.get_primary_interface().name_to_tag("wght")

	_font.base_font = FONT
	_font.variation_opentype = {weight_tag: FONT_WEIGHT}
	_bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.draw.connect(_draw_bars)
	add_child(_bars)
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_stamina_ring)
	add_child(_ring)
	_health_trail = vitals.share(Vitals.Pool.HEALTH)
	_stamina_full_seconds = STAMINA_FULL_HOLD_SECONDS + STAMINA_FADE_SECONDS
	_remember_bars()
	_remember_ring(0.0, vitals.share(Vitals.Pool.STAMINA), false)


func _process(delta: float) -> void:
	_seconds += delta
	_follow_health_trail(delta)
	_follow_stamina(delta)
	_redraw_bars_if_changed()
	_redraw_ring_if_changed()


## Retângulo da barra de vida na tela, para o tamanho de tela screen.
func health_bar_rect(screen: Vector2) -> Rect2:
	var scale: float = screen.y / REFERENCE_HEIGHT
	var width: float = _width_of(Vitals.Pool.HEALTH, screen)

	return Rect2(CORNER_MARGIN * scale, Vector2(width, HEALTH_HEIGHT * scale))


## O da mana, logo abaixo.
func mana_bar_rect(screen: Vector2) -> Rect2:
	var scale: float = screen.y / REFERENCE_HEIGHT
	var health: Rect2 = health_bar_rect(screen)
	var width: float = _width_of(Vitals.Pool.MANA, screen)

	return Rect2(
		Vector2(health.position.x, health.end.y + BAR_GAP * scale),
		Vector2(width, MANA_HEIGHT * scale)
	)


func _width_of(pool: Vitals.Pool, screen: Vector2) -> float:
	var scale: float = screen.y / REFERENCE_HEIGHT
	var widest: float = screen.x * MOST_OF_SCREEN - CORNER_MARGIN.x * scale
	var most: float = (
		HeroAttributes.gained(STAT_BY_POOL[pool], HeroAttributes.MAX_LEVEL)
		+ HeroLevel.gained(pool, PlayerCombat.MAX_LEVEL)
	)
	var grown: float = (vitals.maximum(pool) - PlayerCombat.MAX_BY_POOL[pool]) / most

	# The square root: the first points are seen, even with a high level cap.
	return lerpf(START_WIDTH_BY_POOL[pool] * scale, widest, sqrt(clampf(grown, 0.0, 1.0)))


## "atual/máximo" da vida, como aparece em cima da barra.
func health_text() -> String:
	var health: Vitals.Pool = Vitals.Pool.HEALTH

	return "%d/%d" % [ceili(vitals.value(health)), roundi(vitals.maximum(health))]


## "current / needed XP", as it shows under the XP thread.
func xp_text() -> String:
	return xp_line(combat)


## The HUD and level panel show the same progress. At the cap there is no next level.
static func xp_line(source: PlayerCombat, prefix: String = "") -> String:
	if source.level == PlayerCombat.MAX_LEVEL:
		return "Max level"

	return prefix + "%d / %d XP" % [floori(source.xp), roundi(source.xp_needed())]


## Quanto o anel da estamina aparece agora (0 some, 1 inteiro).
func stamina_ring_opacity() -> float:
	var fade: float = (_stamina_full_seconds - STAMINA_FULL_HOLD_SECONDS) / STAMINA_FADE_SECONDS

	return 1.0 - clampf(fade, 0.0, 1.0)


## Quantas vezes as barras e textos pediram redesenho desde o início (testes).
func bars_redraw_requests() -> int:
	return _bars_redraw_requests


## Quantas vezes o anel da estamina pediu redesenho desde o início (testes).
func stamina_redraw_requests() -> int:
	return _stamina_redraw_requests


func _follow_health_trail(delta: float) -> void:
	var share: float = vitals.share(Vitals.Pool.HEALTH)

	if share >= _health_trail:
		_health_trail = share
		_health_hold = TRAIL_HOLD_SECONDS

		return

	_health_hold -= delta

	if _health_hold <= 0.0:
		_health_trail = maxf(share, _health_trail - TRAIL_SHRINK_PER_SECOND * delta)


func _follow_stamina(delta: float) -> void:
	var is_full: bool = vitals.share(Vitals.Pool.STAMINA) >= 1.0 and not vitals.is_tired()

	_stamina_full_seconds = _stamina_full_seconds + delta if is_full else 0.0


func _redraw_bars_if_changed() -> void:
	var health: Vitals.Pool = Vitals.Pool.HEALTH
	var mana: Vitals.Pool = Vitals.Pool.MANA
	var has_changed: bool = (
		_bars.size != _drawn_bars_size
		or vitals.value(health) != _drawn_health
		or vitals.maximum(health) != _drawn_health_max
		or _health_trail != _drawn_health_trail
		or vitals.value(mana) != _drawn_mana
		or vitals.maximum(mana) != _drawn_mana_max
		or combat.xp != _drawn_xp
		or combat.level != _drawn_level
	)

	if not has_changed:
		return

	_remember_bars()
	_bars_redraw_requests += 1
	_bars.queue_redraw()


func _remember_bars() -> void:
	var health: Vitals.Pool = Vitals.Pool.HEALTH
	var mana: Vitals.Pool = Vitals.Pool.MANA

	_drawn_bars_size = _bars.size
	_drawn_health = vitals.value(health)
	_drawn_health_max = vitals.maximum(health)
	_drawn_health_trail = _health_trail
	_drawn_mana = vitals.value(mana)
	_drawn_mana_max = vitals.maximum(mana)
	_drawn_xp = combat.xp
	_drawn_level = combat.level


func _redraw_ring_if_changed() -> void:
	var opacity: float = stamina_ring_opacity()
	var share: float
	var is_tired_blink: bool
	var has_changed: bool

	if opacity <= 0.0:
		if _drawn_ring_opacity > 0.0:
			_drawn_ring_opacity = 0.0
			_stamina_redraw_requests += 1
			_ring.queue_redraw()

		return

	share = vitals.share(Vitals.Pool.STAMINA)
	is_tired_blink = vitals.is_tired() and _is_tired_blink_on()
	has_changed = (
		_ring.size != _drawn_ring_size
		or opacity != _drawn_ring_opacity
		or share != _drawn_stamina_share
		or is_tired_blink != _drawn_stamina_tired_blink
	)

	if not has_changed:
		return

	_remember_ring(opacity, share, is_tired_blink)
	_stamina_redraw_requests += 1
	_ring.queue_redraw()


func _remember_ring(opacity: float, share: float, is_tired_blink: bool) -> void:
	_drawn_ring_size = _ring.size
	_drawn_ring_opacity = opacity
	_drawn_stamina_share = share
	_drawn_stamina_tired_blink = is_tired_blink


func _is_tired_blink_on() -> bool:
	return fmod(_seconds * TIRED_BLINK_PER_SECOND, 1.0) < 0.5


func _draw_bars() -> void:
	var scale: float = _bars.size.y / REFERENCE_HEIGHT
	var health_rect: Rect2 = health_bar_rect(_bars.size)
	var mana_rect: Rect2 = mana_bar_rect(_bars.size)
	var xp_top: float = mana_rect.end.y + BAR_GAP * scale
	var xp_rect: Rect2 = Rect2(mana_rect.position.x, xp_top, XP_WIDTH * scale, XP_HEIGHT * scale)

	_remember_bars()
	_draw_bar(health_rect, Vitals.Pool.HEALTH, _health_trail, scale)
	_draw_bar(mana_rect, Vitals.Pool.MANA, vitals.share(Vitals.Pool.MANA), scale)
	_draw_xp(xp_rect)
	_draw_texts(health_rect, scale)
	_draw_xp_text(xp_rect, scale)


func _draw_bar(rect: Rect2, pool: Vitals.Pool, trail_share: float, scale: float) -> void:
	var share: float = vitals.share(pool)
	var fill: Rect2 = Rect2(rect.position, Vector2(rect.size.x * share, rect.size.y))
	var trail: Rect2 = Rect2(rect.position, Vector2(rect.size.x * trail_share, rect.size.y))
	var shine_inset: float = rect.size.y * 0.3
	var shine: Rect2 = Rect2(
		fill.position + Vector2(shine_inset, rect.size.y * 0.12),
		Vector2(fill.size.x - shine_inset * 2.0, rect.size.y * SHINE_SHARE)
	)

	_draw_capsule(rect.grow(FRAME_BORDER * scale), FRAME_COLOR, FRAME_BORDER_COLOR, scale)
	_draw_capsule(trail, TRAIL_COLOR, Color.TRANSPARENT, scale)
	_draw_capsule(fill, FILL_BY_POOL[pool], Color.TRANSPARENT, scale)
	_draw_capsule(shine, SHINE_BY_POOL[pool], Color.TRANSPARENT, scale)


func _draw_xp(rect: Rect2) -> void:
	var fill: Rect2 = Rect2(rect.position, Vector2(rect.size.x * combat.xp_share(), rect.size.y))

	_bars.draw_rect(rect, FRAME_COLOR)
	_bars.draw_rect(fill, XP_COLOR)


## Uma cápsula (pontas redondas de meia altura), com a borda clara quando border_color não é
## transparente; o contorno do mesmo tom alisa a beirada.
func _draw_capsule(rect: Rect2, color: Color, border_color: Color, scale: float) -> void:
	var outline: PackedVector2Array
	var edge_color: Color = border_color if border_color.a > 0.0 else color
	var edge_width: float = FRAME_BORDER * scale if border_color.a > 0.0 else 1.0

	# Less than a pixel is nothing to draw.
	if rect.size.x < 1.0 or rect.size.y < 1.0:
		return

	outline = _capsule_outline(rect)
	_bars.draw_colored_polygon(outline, color)
	outline.append(outline[0])
	_bars.draw_polyline(outline, edge_color, edge_width, true)


static func _cap_directions(start: float) -> PackedVector2Array:
	var directions: PackedVector2Array = PackedVector2Array()

	for index in CAP_POINTS + 1:
		var angle: float = start + PI * index / CAP_POINTS

		directions.append(Vector2(cos(angle), sin(angle)))

	return directions


func _capsule_outline(rect: Rect2) -> PackedVector2Array:
	# Never quite half the width: with the two ends on one spot their points fall on each other and
	# the engine refuses the polygon (a nearly empty bar).
	var radius: float = minf(rect.size.y * 0.5, rect.size.x * 0.49)
	var right: Vector2 = Vector2(rect.end.x - radius, rect.get_center().y)
	var left: Vector2 = Vector2(rect.position.x + radius, rect.get_center().y)
	var points: PackedVector2Array = PackedVector2Array()

	points.resize(_right_cap.size() + _left_cap.size())

	for index in _right_cap.size():
		points[index] = right + _right_cap[index] * radius

	for index in _left_cap.size():
		points[_right_cap.size() + index] = left + _left_cap[index] * radius

	return points


func _draw_texts(health_rect: Rect2, scale: float) -> void:
	var size: int = roundi(TEXT_SIZE * scale)
	var outline: int = roundi(TEXT_OUTLINE * scale)
	var baseline: float = health_rect.position.y - TEXT_LIFT * scale
	var numbers: String = health_text()
	var numbers_width: float = _text_width(numbers, size)
	var numbers_spot: Vector2 = Vector2(health_rect.end.x - numbers_width, baseline)
	var level: String = "Lv. %d" % combat.level
	var level_spot: Vector2 = Vector2(health_rect.position.x, baseline)

	_draw_outlined(numbers, numbers_spot, size, outline, TEXT_COLOR)
	_draw_outlined(level, level_spot, size, outline, LEVEL_COLOR)


func _draw_xp_text(xp_rect: Rect2, scale: float) -> void:
	var size: int = roundi(XP_TEXT_SIZE * scale)
	var text: String = xp_text()
	var spot: Vector2 = Vector2(
		xp_rect.end.x - _text_width(text, size), xp_rect.end.y + XP_TEXT_DROP * scale
	)

	_draw_outlined(text, spot, size, roundi(TEXT_OUTLINE * scale), XP_COLOR)


func _text_width(text: String, size: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _draw_outlined(text: String, spot: Vector2, size: int, outline: int, color: Color) -> void:
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT

	_bars.draw_string_outline(_font, spot, text, align, -1, size, outline, TEXT_OUTLINE_COLOR)
	_bars.draw_string(_font, spot, text, align, -1, size, color)


func _draw_stamina_ring() -> void:
	var scale: float = _ring.size.y / REFERENCE_HEIGHT
	var opacity: float = stamina_ring_opacity()
	var center: Vector2 = _ring.size * 0.5 + STAMINA_OFFSET * scale
	var radius: float = STAMINA_RADIUS * scale
	var thickness: float = STAMINA_THICKNESS * scale
	var share: float = vitals.share(Vitals.Pool.STAMINA)
	var is_tired_blink: bool = vitals.is_tired() and _is_tired_blink_on()
	var color: Color = STAMINA_TIRED_COLOR if is_tired_blink else STAMINA_COLOR
	var track: Color = STAMINA_TRACK_COLOR
	var start: float = -PI * 0.5
	var end: float = start + TAU * share

	_remember_ring(opacity, share, is_tired_blink)

	if opacity <= 0.0:
		return

	track.a *= opacity
	color.a *= opacity
	_ring.draw_arc(center, radius, 0.0, TAU, RING_POINTS, track, thickness + 3.0 * scale, true)

	if share > 0.0:
		_ring.draw_arc(center, radius, start, end, RING_POINTS, color, thickness, true)
