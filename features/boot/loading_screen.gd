class_name LoadingScreen
extends CanvasLayer
## A tela de carregamento: uma vista do andar que se aproxima devagar, o nome do jogo, uma dica e um
## fio de ouro que enche. Fica na frente de tudo e segura o mouse até o mundo estar pronto (Boot).

const BACKDROP: Texture2D = preload("res://art/ui/loading/floor_one.webp")
const TITLE_FONT: FontFile = preload("res://art/fonts/IMFellEnglishSC.ttf")
const TITLE: String = "Ascendancy"
const FRONT: int = 120
const GOLD: Color = Color(0.93, 0.79, 0.5)
const INK: Color = Color(0.05, 0.045, 0.08)
const LEAVE_SECONDS: float = 0.6
const TIP_SECONDS: float = 6.0
## Quanto a vista cresce por segundo, e até onde.
const DRIFT: float = 0.004
const DRIFT_LIMIT: float = 1.12
## A barra corre atrás do que já carregou, sem saltos.
const FILL_RATE: float = 4.0
const BAR_SIZE: Vector2 = Vector2(520.0, 3.0)
const TIPS: PackedStringArray = [
	"Hold Q for the spell wheel. The longer you charge, the more of the land you change.",
	"Tap Q to cast your last quick spell again, even in the middle of a fight or a jump.",
	"More Intelligence lets the fireball charge further.",
	"The middle mouse button locks on to a creature.",
	"Alt rolls out of the way. A blow that never lands costs nothing.",
	"A bandit camp keeps its best behind a locked door. Its leader carries the key.",
	"Creatures give up the chase at a town's gate.",
	"More of them come out at night.",
]

var _backdrop: TextureRect = TextureRect.new()
var _tip: Label = Label.new()
var _fill: ColorRect = ColorRect.new()
var _cover: Control = Control.new()
var _progress: float = 0.0
var _seconds: float = 0.0
var _first_tip: int = randi() % TIPS.size()


func _ready() -> void:
	layer = FRONT
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_cover)
	_hang_backdrop()
	_cover.add_child(_shade())
	_cover.add_child(_words())


func _process(delta: float) -> void:
	_seconds += delta
	_backdrop.pivot_offset = _backdrop.size / 2.0
	_backdrop.scale = Vector2.ONE * minf(1.0 + _seconds * DRIFT, DRIFT_LIMIT)
	_fill.size.x = lerpf(_fill.size.x, BAR_SIZE.x * _progress, minf(delta * FILL_RATE, 1.0))
	_tip.text = tip_at(_seconds)


## share de 0 a 1; nunca volta para trás.
func show_progress(share: float) -> void:
	_progress = clampf(share, _progress, 1.0)


## Anda um pouco na direção de share: para a espera de que não se sabe o tamanho.
func creep(share: float) -> void:
	show_progress(lerpf(_progress, share, 0.02))


func progress() -> float:
	return _progress


func tip_at(seconds: float) -> String:
	return TIPS[(_first_tip + floori(seconds / TIP_SECONDS)) % TIPS.size()]


func leave() -> void:
	var fade: Tween = create_tween()

	show_progress(1.0)
	fade.tween_property(_cover, "modulate:a", 0.0, LEAVE_SECONDS)
	await fade.finished
	hide()


func _hang_backdrop() -> void:
	_backdrop.texture = BACKDROP
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.add_child(_backdrop)


## Escurece embaixo, onde ficam as letras.
func _shade() -> TextureRect:
	var shade: TextureRect = TextureRect.new()
	var ramp: Gradient = Gradient.new()
	var fall: GradientTexture2D = GradientTexture2D.new()

	ramp.set_color(0, Color(INK, 0.1))
	ramp.set_color(1, Color(INK, 0.94))
	ramp.add_point(0.45, Color(INK, 0.12))
	fall.gradient = ramp
	fall.fill_to = Vector2(0.0, 1.0)
	shade.texture = fall
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE

	return shade


func _words() -> VBoxContainer:
	var words: VBoxContainer = VBoxContainer.new()
	var title: Label = Label.new()
	var track: ColorRect = ColorRect.new()

	title.text = TITLE
	title.add_theme_font_override("font", TITLE_FONT)
	_write(title, 84, GOLD)
	_write(_tip, 22, Color(0.9, 0.88, 0.84, 0.92))
	track.color = Color(GOLD, 0.22)
	track.custom_minimum_size = BAR_SIZE
	track.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fill.color = GOLD
	_fill.size = Vector2(0.0, BAR_SIZE.y)
	track.add_child(_fill)

	for line: Control in [title, track, _tip]:
		words.add_child(line)

	words.add_theme_constant_override("separation", 18)
	words.alignment = BoxContainer.ALIGNMENT_END
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.set_anchors_preset(Control.PRESET_FULL_RECT)
	words.offset_bottom = -64.0

	return words


static func _write(label: Label, size: int, color: Color) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(INK, 0.8))
	label.add_theme_constant_override("shadow_offset_y", 2)
