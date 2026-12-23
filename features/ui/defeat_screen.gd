class_name DefeatScreen
extends CanvasLayer
## The player's fall on the screen, as in Elden Ring and Dark Souls 3: with the body on the ground
## the picture darkens to black under the words of defeat, and clears again once the player is back
## in town. PlayerCombat says when; here only the picture.

const WORDS: String = "YOU FELL"
const INK: Color = Color("a3261c")
const FONT_SIZE: int = 96
const LETTER_GAP: int = 14
const DARKEN_SECONDS: float = 1.5
const CLEAR_SECONDS: float = 1.0
## Over the bars, the toasts and the level-up badge; under the menus.
const LAYER: int = 9

var _shade: ColorRect = ColorRect.new()
var _words: Label = Label.new()
var _fade: Tween


func _ready() -> void:
	var font: FontVariation = InventoryStyle.font(800)

	layer = LAYER
	font.spacing_glyph = LETTER_GAP
	_shade.color = Color.BLACK
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.modulate.a = 0.0
	_words.text = WORDS
	_words.set_anchors_preset(Control.PRESET_FULL_RECT)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_theme_font_override(&"font", font)
	_words.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_words.add_theme_color_override(&"font_color", INK)
	# The words go dark and clear with the shade (its modulate reaches the children).
	_shade.add_child(_words)
	add_child(_shade)
	visible = false


## How dark the screen is now, 0 to 1.
func darkness() -> float:
	return _shade.modulate.a if visible else 0.0


func darken() -> void:
	_fade_to(1.0, DARKEN_SECONDS)


func clear() -> void:
	_fade_to(0.0, CLEAR_SECONDS)
	_fade.tween_callback(hide)


func _fade_to(alpha: float, seconds: float) -> void:
	if _fade != null:
		_fade.kill()

	visible = true
	_fade = create_tween()
	_fade.tween_property(_shade, "modulate:a", alpha, seconds)
