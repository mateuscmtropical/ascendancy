class_name BossBanner
extends Control
## A palavra da vitória no alto da tela, larga, dourada, abrindo devagar numa faixa escura,
## enquanto o facho sobe (BossTriumph): a pausa que Elden Ring e Dark Souls dão depois do chefe. O
## nome dele e o que ele deu continuam embaixo (BossBar). Medidas para uma tela de 1080 de altura;
## números do Claude, dono não escolheu.

const GROUP: StringName = &"boss_banner"
const TEXT: String = "VANQUISHED"
const TEXT_SIZE: float = 92.0
## O meio da faixa, em parte da altura da tela: acima do prêmio, que fica no meio dela.
const HEIGHT_SHARE: float = 0.2
const BAND: float = 190.0
const BAND_COLOR: Color = Color(0.03, 0.02, 0.04, 0.62)
const GOLD: Color = Color(1.0, 0.86, 0.55)
const GLOW: Color = Color(1.0, 0.62, 0.2, 0.2)
const LINE_COLOR: Color = Color(1.0, 0.8, 0.46, 0.75)
## Espaço entre as letras, do começo ao fim, e quanto a palavra cresce.
const SPREAD: Vector2 = Vector2(10.0, 26.0)
const FADE: Vector2 = Vector2(0.5, 1.0)
const SECONDS: float = 4.6

var _age: float = INF


func _ready() -> void:
	add_to_group(GROUP)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func _process(delta: float) -> void:
	if not visible:
		return

	_age += delta
	visible = _age < SECONDS
	queue_redraw()


func open() -> void:
	_age = 0.0
	show()


func _draw() -> void:
	var scale_by: float = size.y / BossBar.REFERENCE_HEIGHT
	var shown: float = minf(_age / FADE.x, (SECONDS - _age) / FADE.y)
	var alpha: float = smoothstep(0.0, 1.0, shown)
	var middle: float = size.y * HEIGHT_SHARE
	var half: float = BAND * 0.5 * scale_by * smoothstep(0.0, FADE.x, _age)

	if alpha <= 0.0:
		return

	_draw_band(middle, half, alpha)
	_draw_line_at(middle - half, alpha)
	_draw_line_at(middle + half, alpha)
	_draw_word(middle, scale_by, alpha)


## A faixa some para os dois lados.
func _draw_band(middle: float, half: float, alpha: float) -> void:
	var dark: Color = Color(BAND_COLOR, BAND_COLOR.a * alpha)
	var clear: Color = Color(BAND_COLOR, 0.0)

	for side: float in [-1.0, 1.0]:
		var center: float = size.x * 0.5
		var end: float = center + size.x * 0.5 * side

		draw_polygon(
			[
				Vector2(center, middle - half),
				Vector2(end, middle - half),
				Vector2(end, middle + half),
				Vector2(center, middle + half)
			],
			[dark, clear, clear, dark]
		)


func _draw_line_at(y: float, alpha: float) -> void:
	var bright: Color = Color(LINE_COLOR, LINE_COLOR.a * alpha)
	var clear: Color = Color(LINE_COLOR, 0.0)
	var reach: float = size.x * 0.34 * smoothstep(0.0, 1.2, _age)

	draw_polyline_colors(
		[
			Vector2(size.x * 0.5 - reach, y),
			Vector2(size.x * 0.5, y),
			Vector2(size.x * 0.5 + reach, y)
		],
		[clear, bright, clear],
		2.0
	)


func _draw_word(middle: float, scale_by: float, alpha: float) -> void:
	var grown: float = lerpf(1.0, 1.07, clampf(_age / SECONDS, 0.0, 1.0))
	var letter_size: int = maxi(roundi(TEXT_SIZE * scale_by * grown), 1)
	var gap: float = lerpf(SPREAD.x, SPREAD.y, 1.0 - exp(-_age * 0.9)) * scale_by
	var widths: Array[float] = []
	var whole: float = 0.0

	for letter in TEXT:
		widths.append(
			BossBar.FONT.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, letter_size).x
		)
		whole += widths[-1]

	var pen: Vector2 = Vector2(
		(size.x - whole - gap * (TEXT.length() - 1)) * 0.5, middle + letter_size * 0.3
	)

	for index in TEXT.length():
		for halo: int in [26, 14, 6]:
			draw_string_outline(
				BossBar.FONT,
				pen,
				TEXT[index],
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				letter_size,
				maxi(roundi(halo * scale_by), 1),
				Color(GLOW, GLOW.a * alpha)
			)

		draw_string(
			BossBar.FONT,
			pen,
			TEXT[index],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			letter_size,
			Color(GOLD, alpha)
		)
		pen.x += widths[index] + gap
