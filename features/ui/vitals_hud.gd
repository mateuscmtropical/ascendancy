class_name VitalsHud
extends CanvasLayer
## Barras do jogador embaixo à esquerda: vida (vermelho), mana (azul) e estamina (verde). O que
## acabou de sair fica um instante claro antes de encolher; estamina cansada pisca apagada. Só lê
## o Vitals (nada de cópia dos números aqui).

const ORDER: Array[Vitals.Pool] = [Vitals.Pool.HEALTH, Vitals.Pool.MANA, Vitals.Pool.STAMINA]
const COLOR_BY_POOL: Dictionary[Vitals.Pool, Color] = {
	Vitals.Pool.HEALTH: Color(0.86, 0.16, 0.14),
	Vitals.Pool.MANA: Color(0.2, 0.42, 0.95),
	Vitals.Pool.STAMINA: Color(0.3, 0.8, 0.28),
}
## Largura de cada barra por ponto do máximo do jogador: barra maior quando o máximo sobe.
const WIDTH_PER_POINT: float = 1.6
const BAR_HEIGHT: float = 14.0
const BAR_GAP: float = 6.0
const MARGIN: Vector2 = Vector2(28.0, 30.0)
const FRAME_COLOR: Color = Color(0.05, 0.04, 0.06, 0.7)
const FRAME_BORDER: float = 2.0
const TRAIL_COLOR: Color = Color(1.0, 0.95, 0.85, 0.85)
## O rastro claro espera isto e depois encolhe a esta parte da barra por segundo.
const TRAIL_HOLD_SECONDS: float = 0.4
const TRAIL_SHRINK_PER_SECOND: float = 0.8
const TIRED_COLOR: Color = Color(0.45, 0.5, 0.45)
const TIRED_BLINK_PER_SECOND: float = 3.0
## XP: barra fina embaixo das três, com o nível à esquerda dela.
const XP_HEIGHT: float = 4.0
const XP_COLOR: Color = Color(0.95, 0.78, 0.3)
const LEVEL_FONT_SIZE: int = 16
const LEVEL_GAP: float = 8.0

@export var vitals: Vitals
@export var combat: PlayerCombat

var _bars: Control = Control.new()
var _trail_by_pool: Dictionary[Vitals.Pool, float] = {}
var _hold_by_pool: Dictionary[Vitals.Pool, float] = {}
var _seconds: float = 0.0


func _ready() -> void:
	_bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.draw.connect(_draw_bars)
	add_child(_bars)

	for pool in ORDER:
		_trail_by_pool[pool] = vitals.share(pool)
		_hold_by_pool[pool] = 0.0


func _process(delta: float) -> void:
	_seconds += delta

	for pool in ORDER:
		_follow_trail(pool, delta)

	_bars.queue_redraw()


func _follow_trail(pool: Vitals.Pool, delta: float) -> void:
	var share: float = vitals.share(pool)

	if share >= _trail_by_pool[pool]:
		_trail_by_pool[pool] = share
		_hold_by_pool[pool] = TRAIL_HOLD_SECONDS

		return

	_hold_by_pool[pool] -= delta

	if _hold_by_pool[pool] <= 0.0:
		_trail_by_pool[pool] = maxf(share, _trail_by_pool[pool] - TRAIL_SHRINK_PER_SECOND * delta)


func _draw_bars() -> void:
	var bottom: float = _bars.size.y - MARGIN.y - XP_HEIGHT - BAR_GAP

	_draw_xp(Vector2(MARGIN.x, bottom + BAR_GAP))

	for index in ORDER.size():
		var pool: Vitals.Pool = ORDER[ORDER.size() - 1 - index]
		var top: float = bottom - (index + 1) * BAR_HEIGHT - index * BAR_GAP

		_draw_bar(pool, Vector2(MARGIN.x, top))


func _draw_bar(pool: Vitals.Pool, corner: Vector2) -> void:
	var width: float = vitals.maximum(pool) * WIDTH_PER_POINT
	var frame: Rect2 = Rect2(corner, Vector2(width, BAR_HEIGHT)).grow(FRAME_BORDER)
	var trail: Rect2 = Rect2(corner, Vector2(width * _trail_by_pool[pool], BAR_HEIGHT))
	var fill: Rect2 = Rect2(corner, Vector2(width * vitals.share(pool), BAR_HEIGHT))
	var is_blinking: bool = pool == Vitals.Pool.STAMINA and vitals.is_tired()
	var blink_on: bool = fmod(_seconds * TIRED_BLINK_PER_SECOND, 1.0) < 0.5
	var color: Color = TIRED_COLOR if is_blinking and blink_on else COLOR_BY_POOL[pool]

	_bars.draw_rect(frame, FRAME_COLOR)
	_bars.draw_rect(trail, TRAIL_COLOR)
	_bars.draw_rect(fill, color)


func _draw_xp(corner: Vector2) -> void:
	var width: float = vitals.maximum(Vitals.Pool.HEALTH) * WIDTH_PER_POINT
	var frame: Rect2 = Rect2(corner, Vector2(width, XP_HEIGHT)).grow(1.0)
	var fill: Rect2 = Rect2(corner, Vector2(width * combat.xp_share(), XP_HEIGHT))
	var label_spot: Vector2 = corner + Vector2(width + LEVEL_GAP, XP_HEIGHT)

	_bars.draw_rect(frame, FRAME_COLOR)
	_bars.draw_rect(fill, XP_COLOR)
	_bars.draw_string(
		ThemeDB.fallback_font,
		label_spot,
		"Lv %d" % combat.level,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		LEVEL_FONT_SIZE,
		XP_COLOR
	)
