class_name BossBar
extends CanvasLayer
## A barra do chefe, embaixo da tela como no Elden Ring: o nome em cima do começo, a vida em
## vermelho, o que acabou de sair num rastro claro que encolhe, e um risco na metade de quem tem
## segunda fase. O de três fases (o cavaleiro) tem três barras iguais a essa, uma por fase, e a de
## cima esvazia primeiro (dono, 29/12: "3 barras mas no mesmo estilo dos outros bosses"). Só lê os
## números do Boss. Vencido o chefe, o nome vira a notícia e embaixo da barra aparece o que ele
## deu, como a caixa do item ganho depois do "ENEMY FELLED" do Elden Ring (o aviso
## de coleta do canto passava despercebido, dono em 21/12). Medidas em pixels de uma tela de 1080 de
## altura; números do Claude, dono não escolheu.

const REFERENCE_HEIGHT: float = 1080.0
const FONT: FontFile = preload("res://art/fonts/IMFellEnglishSC.ttf")
const NAME_SIZE: int = 34
const NAME_OUTLINE: int = 8
const NAME_COLOR: Color = Color(0.95, 0.91, 0.82)
const OUTLINE_COLOR: Color = Color(0.06, 0.05, 0.08, 0.9)
const WIDTH: float = 980.0
const MAX_WIDTH_SHARE: float = 0.62
const HEIGHT: float = 13.0
## Da borda de baixo da tela até a barra.
const BOTTOM_MARGIN: float = 116.0
const NAME_LIFT: float = 12.0
## O vão entre as barras de quem tem uma por fase.
const ROW_GAP: float = 9.0
const FRAME: float = 2.0
const FRAME_COLOR: Color = Color(0.62, 0.52, 0.34, 0.9)
const TRACK_COLOR: Color = Color(0.07, 0.05, 0.07, 0.78)
const FILL_COLOR: Color = Color(0.66, 0.11, 0.1)
const SHINE_COLOR: Color = Color(1.0, 0.5, 0.42, 0.35)
const TRAIL_COLOR: Color = Color(0.98, 0.86, 0.6, 0.9)
const NOTCH_COLOR: Color = Color(0.95, 0.91, 0.82, 0.7)
const TRAIL_HOLD_SECONDS: float = 0.5
const TRAIL_SHRINK_PER_SECOND: float = 0.45
const FADE_SECONDS: float = 0.5
## A barra enche do zero quando a luta começa.
const FILL_SECONDS: float = 1.2
## Parado na tela depois da vitória: tempo de ler a lista do que ganhou.
const DEFEATED_SECONDS: float = 6.0
const DEFEATED_TEXT: String = "%s has fallen"
const PRIZE_TEXT: String = "Obtained: %s"
const PRIZE_SIZE: int = 26
const PRIZE_COLOR: Color = Color(0.98, 0.86, 0.6)
## Da barra até a linha do prêmio, embaixo dela.
const PRIZE_DROP: float = 34.0

var shown_text: String = ""
## A linha do que o chefe deu (vazia até a vitória).
var prize_text: String = ""

var _bar: Control = Control.new()
var _banner: BossBanner = BossBanner.new()
## O prêmio já pode ser lido (reveal_prize).
var _is_prize_told: bool = true
var _share: float = 1.0
var _trail: float = 1.0
var _hold: float = 0.0
var _opening: float = 1.0
## Onde fica o risco da segunda fase (parte da vida); 0, sem risco.
var _notch: float = 0.0
## O pedaço da vida que cada barra mostra (de, até), da de cima para a de baixo.
var _rows: Array[Vector2] = [Vector2(0.0, 1.0)]
var _tween: Tween


func _ready() -> void:
	layer = 6
	_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.modulate.a = 0.0
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	add_child(_banner)


func _process(delta: float) -> void:
	if _bar.modulate.a <= 0.0:
		return

	_hold = maxf(_hold - delta, 0.0)

	if _hold <= 0.0:
		_trail = maxf(_trail - TRAIL_SHRINK_PER_SECOND * delta, _share)

	_bar.queue_redraw()


## A luta começou: o nome, e a vida em que ele muda de fase (turns, da maior para a menor). Uma
## troca é um risco na barra; duas ou mais, uma barra por fase.
func open(boss_name: String, turns: Array = []) -> void:
	var ends: Array = [1.0] + turns + [0.0] if turns.size() > 1 else [1.0, 0.0]

	shown_text = boss_name
	prize_text = ""
	_notch = turns[0] if turns.size() == 1 else 0.0
	_rows.assign(
		range(ends.size() - 1).map(
			func(row: int) -> Vector2: return Vector2(ends[row + 1], ends[row])
		)
	)
	_share = 1.0
	_trail = 1.0
	_opening = 0.0
	_fade_to(1.0)
	_tween.parallel().tween_property(self, "_opening", 1.0, FILL_SECONDS)


## A vida do chefe agora (0 a 1).
func show_share(share: float) -> void:
	if share < _share:
		_hold = TRAIL_HOLD_SECONDS

	_share = share


func close() -> void:
	_fade_to(0.0)


## O chefe caiu: o nome vira a notícia, o que ele deu fica pronto para aparecer embaixo quando se
## vê o prêmio (reveal_prize), e tudo some depois.
func announce_defeat(prizes: Array[StringName] = []) -> void:
	var names: PackedStringArray = PackedStringArray()

	for item in prizes:
		names.append(ItemCatalog.info(item)["name"])

	shown_text = DEFEATED_TEXT % shown_text
	prize_text = PRIZE_TEXT % ", ".join(names) if not names.is_empty() else ""
	_is_prize_told = false
	_linger()


## A palavra da vitória no alto da tela, com o facho.
func cheer() -> void:
	_banner.open()


## O prêmio apareceu no facho: a linha dele também, com o tempo inteiro de ler.
func reveal_prize() -> void:
	_is_prize_told = true

	if not prize_text.is_empty():
		_linger()


## O que a queda dele mudou no mundo, no lugar do nome.
func tell(news: String) -> void:
	shown_text = news
	prize_text = ""
	_linger()


func _linger() -> void:
	_fade_to(1.0)
	_tween.tween_interval(DEFEATED_SECONDS)
	_tween.tween_property(_bar, "modulate:a", 0.0, FADE_SECONDS)


func rows() -> Array[Vector2]:
	return _rows


## Quanto da barra desta linha está cheio com esta vida.
static func fill_of(row: Vector2, share: float) -> float:
	return clampf(inverse_lerp(row.x, row.y, share), 0.0, 1.0)


## Largura da barra na tela dada, encolhendo em telas estreitas ou 4:3.
static func bar_width_for(screen: Vector2) -> float:
	var scale_by: float = screen.y / REFERENCE_HEIGHT

	return minf(WIDTH * scale_by, screen.x * MAX_WIDTH_SHARE)


func is_shown() -> bool:
	return _bar.modulate.a > 0.0


func _fade_to(alpha: float) -> void:
	if _tween != null:
		_tween.kill()

	_tween = create_tween()
	_tween.tween_property(_bar, "modulate:a", alpha, FADE_SECONDS)


func _draw_bar() -> void:
	var screen: Vector2 = _bar.size
	var scale_by: float = screen.y / REFERENCE_HEIGHT
	var size: Vector2 = Vector2(bar_width_for(screen), HEIGHT * scale_by)
	var corner: Vector2 = Vector2(
		(screen.x - size.x) * 0.5, screen.y - BOTTOM_MARGIN * scale_by - size.y
	)
	var text_size: int = roundi(NAME_SIZE * scale_by)
	var step: float = size.y + ROW_GAP * scale_by
	var text_at: Vector2 = corner - Vector2(0.0, NAME_LIFT * scale_by + step * (_rows.size() - 1))

	while (
		text_size > 12
		and FONT.get_string_size(shown_text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x > size.x
	):
		text_size -= 1

	for row in _rows.size():
		var lift: float = step * (_rows.size() - 1 - row)

		_draw_health(Rect2(corner - Vector2(0.0, lift), size), _rows[row], scale_by)

	if not prize_text.is_empty() and _is_prize_told:
		_draw_prizes(corner + Vector2(0.0, size.y + PRIZE_DROP * scale_by), size.x, scale_by)

	_bar.draw_string_outline(
		FONT,
		text_at,
		shown_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		size.x,
		text_size,
		roundi(NAME_OUTLINE * scale_by),
		OUTLINE_COLOR
	)
	_bar.draw_string(
		FONT, text_at, shown_text, HORIZONTAL_ALIGNMENT_LEFT, size.x, text_size, NAME_COLOR
	)


func _draw_health(bar: Rect2, row: Vector2, scale_by: float) -> void:
	var corner: Vector2 = bar.position
	var size: Vector2 = bar.size
	var filled: float = size.x * fill_of(row, _share * _opening)
	var trailed: float = size.x * fill_of(row, _trail * _opening)

	_bar.draw_rect(bar.grow(FRAME * scale_by), FRAME_COLOR)
	_bar.draw_rect(Rect2(corner, size), TRACK_COLOR.lerp(Color.BLACK, 0.4))
	_bar.draw_rect(Rect2(corner, Vector2(trailed, size.y)), TRAIL_COLOR)
	_bar.draw_rect(Rect2(corner, Vector2(filled, size.y)), FILL_COLOR)
	_bar.draw_rect(Rect2(corner, Vector2(filled, size.y * 0.35)), SHINE_COLOR)

	if _notch > 0.0:
		_draw_notch(corner, size, scale_by)


func _draw_notch(corner: Vector2, size: Vector2, scale_by: float) -> void:
	var x: float = corner.x + size.x * _notch
	var reach: float = 3.0 * scale_by

	_bar.draw_line(
		Vector2(x, corner.y - reach),
		Vector2(x, corner.y + size.y + reach),
		NOTCH_COLOR,
		2.0 * scale_by
	)


## A lista quebra em linhas na largura da barra (o set inteiro não cabe numa só).
func _draw_prizes(text_at: Vector2, width: float, scale_by: float) -> void:
	var text_size: int = roundi(PRIZE_SIZE * scale_by)

	_bar.draw_multiline_string_outline(
		FONT,
		text_at,
		prize_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		width,
		text_size,
		-1,
		roundi(NAME_OUTLINE * scale_by),
		OUTLINE_COLOR
	)
	_bar.draw_multiline_string(
		FONT, text_at, prize_text, HORIZONTAL_ALIGNMENT_LEFT, width, text_size, -1, PRIZE_COLOR
	)
