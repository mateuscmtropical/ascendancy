class_name PlaceTitle
extends CanvasLayer
## Quem passa por uma porta que leva a outro lugar: a tela escurece, o corpo muda de lugar no escuro
## e ela clareia com o nome de onde se chegou. O nome também aparece sozinho, em cada salão pisado
## pela primeira vez, como o das áreas de Dark Souls e Elden Ring: nasce, respira e some, sem parar
## o jogo. Medidas para uma tela de 1080 de altura; números do Claude.

const FONT: FontFile = preload("res://art/fonts/IMFellEnglishSC.ttf")
const INK: Color = Color("eee4d0")
const HALO: Color = Color(0.0, 0.0, 0.0, 0.7)
const LINE: Color = Color(0.93, 0.88, 0.76, 0.55)
const REFERENCE_HEIGHT: float = 1080.0
const FONT_SIZE: int = 76
const LETTER_GAP: int = 9
const HALO_SIZE: int = 14
## O nome fica nesta parte da altura da tela, acima da luta.
const HEIGHT_SHARE: float = 0.24
const LINE_HALF: float = 210.0
const LINE_DROP: float = 62.0
const DARKEN_SECONDS: float = 0.45
const DARK_SECONDS: float = 0.35
const CLEAR_SECONDS: float = 0.9
const NAME_IN_SECONDS: float = 0.9
const NAME_HOLD_SECONDS: float = 1.9
const NAME_OUT_SECONDS: float = 1.1
## Por cima das barras e por baixo dos menus, junto da tela da queda (DefeatScreen).
const LAYER: int = 9

var _shade: ColorRect = ColorRect.new()
var _name: Label = Label.new()
var _line: ColorRect = ColorRect.new()
var _fade: Tween
var _naming: Tween


func _init() -> void:
	name = "PlaceTitle"
	layer = LAYER


func _ready() -> void:
	_shade.color = Color.BLACK
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.modulate.a = 0.0
	_line.color = LINE
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_color_override(&"font_color", INK)
	_name.add_theme_color_override(&"font_outline_color", HALO)

	for part: Control in [_shade, _name, _line]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)

	_show_words(0.0)
	get_viewport().size_changed.connect(_fit)
	_fit()


## Quanto a tela está escura agora, de 0 a 1.
func darkness() -> float:
	return _shade.modulate.a


## O que está escrito agora; vazio, nada à vista.
func words() -> String:
	return _name.text if _name.modulate.a > 0.0 else ""


## Escurece, faz move() no escuro e clareia com o nome de onde se chegou. veil: a cor que enche a
## tela; after: quanto espera antes de começar.
func pass_through(
	place: String, move: Callable, veil: Color = Color.BLACK, after: float = 0.0
) -> void:
	if _fade != null:
		_fade.kill()

	_shade.color = veil
	_fade = _physics_tween()

	if after > 0.0:
		_fade.tween_interval(after)

	_fade.tween_property(_shade, "modulate:a", 1.0, DARKEN_SECONDS)
	_fade.tween_callback(move)
	_fade.tween_interval(DARK_SECONDS)
	_fade.tween_property(_shade, "modulate:a", 0.0, CLEAR_SECONDS)
	_fade.parallel().tween_callback(show_name.bind(place))


func show_name(place: String) -> void:
	if _naming != null:
		_naming.kill()

	_name.text = place
	_show_words(0.0)
	_fit()

	if place.is_empty():
		return

	_naming = _physics_tween()
	_naming.tween_method(_show_words, 0.0, 1.0, NAME_IN_SECONDS)
	_naming.tween_interval(NAME_HOLD_SECONDS)
	_naming.tween_method(_show_words, 1.0, 0.0, NAME_OUT_SECONDS)


func _show_words(share: float) -> void:
	_name.modulate.a = share
	_line.modulate.a = share
	_line.scale.x = smoothstep(0.0, 1.0, share)


func _physics_tween() -> Tween:
	var tween: Tween = create_tween()

	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

	return tween


func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var scale_by: float = screen.y / REFERENCE_HEIGHT
	var letters: FontVariation = FontVariation.new()

	letters.base_font = FONT
	letters.spacing_glyph = roundi(LETTER_GAP * scale_by)
	_name.add_theme_font_override(&"font", letters)
	_name.add_theme_font_size_override(&"font_size", roundi(FONT_SIZE * scale_by))
	_name.add_theme_constant_override(&"outline_size", roundi(HALO_SIZE * scale_by))
	_name.size = Vector2(screen.x, FONT_SIZE * scale_by * 1.4)
	_name.position = Vector2(0.0, screen.y * HEIGHT_SHARE - _name.size.y * 0.5)
	_line.size = Vector2(LINE_HALF * 2.0 * scale_by, maxf(2.0 * scale_by, 1.0))
	_line.pivot_offset = _line.size * 0.5
	_line.position = Vector2(
		screen.x * 0.5 - _line.size.x * 0.5, screen.y * HEIGHT_SHARE + LINE_DROP * scale_by
	)
