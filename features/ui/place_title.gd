class_name PlaceTitle
extends CanvasLayer
## Quem passa por uma porta que leva a outro lugar: a tela escurece, o corpo muda de lugar no escuro
## e ela clareia com o nome de onde se chegou. O nome também aparece sozinho, em cada salão pisado
## pela primeira vez, como o das áreas de Dark Souls e Elden Ring: nasce, respira e some, sem parar
## o jogo. Se o lugar ainda vai ser montado, o nome espera já no escuro, sobre brasas que sobem
## devagar, e a linha debaixo dele cresce conforme a obra anda. Medidas para uma tela de 1080 de
## altura; números do Claude.

const FONT: FontFile = preload("res://art/fonts/IMFellEnglishSC.ttf")
const EMBERS: Shader = preload("res://art/shaders/waiting_embers.gdshader")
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
## As palavras debaixo da linha, só na espera.
const WORDS_SIZE: int = 30
const WORDS_OUTLINE: int = 8
const WORDS_WIDTH_SHARE: float = 0.86
const WORDS_DROP: float = 104.0
const WORDS_STRENGTH: float = 0.72
## A linha corre atrás do que já ficou pronto, sem saltos, e nunca nasce do nada.
const FILL_RATE: float = 4.0
const LEAST_LINE: float = 0.02
## O mais que as brasas andam num quadro (s): num demorado elas param, e não saltam.
const LONGEST_STEP: float = 0.05
## Por cima das barras e por baixo dos menus, junto da tela da queda (DefeatScreen).
const LAYER: int = 9

var _shade: ColorRect = ColorRect.new()
var _embers: ColorRect = ColorRect.new()
var _ember_seconds: float = 0.0
var _name: Label = Label.new()
var _line: ColorRect = ColorRect.new()
var _waiting_words: Label = Label.new()
var _fade: Tween
var _naming: Tween
var _is_waiting: bool = false
var _progress: float = 0.0


func _init() -> void:
	name = "PlaceTitle"
	layer = LAYER


func _ready() -> void:
	_shade.color = Color.BLACK
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.modulate.a = 0.0
	_embers.set_anchors_preset(Control.PRESET_FULL_RECT)
	_embers.material = ShaderMaterial.new()
	(_embers.material as ShaderMaterial).shader = EMBERS
	_embers.hide()
	_line.color = LINE
	_waiting_words.modulate.a = 0.0

	for label: Label in [_name, _waiting_words]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override(&"font_color", INK)
		label.add_theme_color_override(&"font_outline_color", HALO)

	for part: Control in [_shade, _embers, _name, _line, _waiting_words]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)

	_show_words(0.0)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _process(delta: float) -> void:
	if _is_waiting:
		_line.scale.x = lerpf(_line.scale.x, _progress, minf(delta * FILL_RATE, 1.0))

	if _embers.visible:
		_ember_seconds += minf(delta, LONGEST_STEP)
		(_embers.material as ShaderMaterial).set_shader_parameter(&"seconds", _ember_seconds)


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


## O mesmo para um lugar que ainda vai ser montado. work é quem o monta e põe o corpo nele, aos
## poucos: recebe show_progress, e espera-se por ele no escuro, com o nome do lugar e, debaixo da
## linha, words.
func pass_through_when_ready(place: String, words_below: String, work: Callable) -> void:
	if _fade != null:
		_fade.kill()

	_shade.color = Color.BLACK
	_fade = _physics_tween()
	_fade.tween_property(_shade, "modulate:a", 1.0, DARKEN_SECONDS)
	await _fade.finished
	_begin_waiting(place, words_below)
	await work.call(show_progress)
	_end_waiting()
	_fade = _physics_tween()
	_fade.tween_interval(DARK_SECONDS)
	_fade.tween_property(_shade, "modulate:a", 0.0, CLEAR_SECONDS)


## share de 0 a 1 do que já está pronto; nunca volta para trás.
func show_progress(share: float) -> void:
	_progress = clampf(share, _progress, 1.0)


func is_crossing() -> bool:
	return _is_waiting or (_fade != null and _fade.is_running())


func is_waiting() -> bool:
	return _is_waiting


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
	_let_go_of_the_name()


func _let_go_of_the_name() -> void:
	_naming.tween_interval(NAME_HOLD_SECONDS)
	_naming.tween_method(_show_words, 1.0, 0.0, NAME_OUT_SECONDS)


func _begin_waiting(place: String, words_below: String) -> void:
	if _naming != null:
		_naming.kill()

	_is_waiting = true
	_progress = LEAST_LINE
	_name.text = place
	_waiting_words.text = words_below
	_fit()
	_line.scale.x = 0.0
	_kindle(0.0)
	_embers.show()
	_naming = _physics_tween().set_parallel()
	_naming.tween_method(_kindle, 0.0, 1.0, NAME_IN_SECONDS)
	_naming.tween_property(_name, "modulate:a", 1.0, NAME_IN_SECONDS)
	_naming.tween_property(_line, "modulate:a", 1.0, NAME_IN_SECONDS)
	_naming.tween_property(_waiting_words, "modulate:a", WORDS_STRENGTH, NAME_IN_SECONDS)


## O nome já está no lugar em que se lê ao chegar: fica, e sai como o dos outros.
func _end_waiting() -> void:
	_is_waiting = false
	_naming.kill()
	_naming = _physics_tween()
	_naming.tween_property(_name, "modulate:a", 1.0, DARK_SECONDS)
	_naming.parallel().tween_property(_line, "modulate:a", 1.0, DARK_SECONDS)
	_naming.parallel().tween_property(_line, "scale:x", 1.0, DARK_SECONDS)
	_naming.parallel().tween_property(_waiting_words, "modulate:a", 0.0, DARK_SECONDS)
	_naming.parallel().tween_method(_kindle, 1.0, 0.0, DARK_SECONDS)
	_naming.tween_callback(_embers.hide)
	_let_go_of_the_name()


## Quanto se vê das brasas da espera, de 0 a 1.
func _kindle(strength: float) -> void:
	(_embers.material as ShaderMaterial).set_shader_parameter(&"strength", strength)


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
	var words_width: float = screen.x * WORDS_WIDTH_SHARE

	letters.base_font = FONT
	letters.spacing_glyph = roundi(LETTER_GAP * scale_by)
	_name.add_theme_font_override(&"font", letters)
	_name.add_theme_font_size_override(&"font_size", roundi(FONT_SIZE * scale_by))
	_name.add_theme_constant_override(&"outline_size", roundi(HALO_SIZE * scale_by))
	_name.size = Vector2(screen.x, FONT_SIZE * scale_by * 1.4)
	_name.position = Vector2(0.0, screen.y * HEIGHT_SHARE - _name.size.y * 0.5)
	_waiting_words.add_theme_font_override(&"font", FONT)
	_waiting_words.add_theme_font_size_override(&"font_size", roundi(WORDS_SIZE * scale_by))
	_waiting_words.add_theme_constant_override(
		&"outline_size", maxi(roundi(WORDS_OUTLINE * scale_by), 1)
	)
	_waiting_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_waiting_words.size = Vector2(words_width, WORDS_SIZE * scale_by * 3.0)
	_waiting_words.position = Vector2(
		(screen.x - words_width) * 0.5, screen.y * HEIGHT_SHARE + WORDS_DROP * scale_by
	)
	_line.size = Vector2(LINE_HALF * 2.0 * scale_by, maxf(2.0 * scale_by, 1.0))
	_line.pivot_offset = _line.size * 0.5
	_line.position = Vector2(
		screen.x * 0.5 - _line.size.x * 0.5, screen.y * HEIGHT_SHARE + LINE_DROP * scale_by
	)
