class_name HurtFlash
extends CanvasLayer
## Red at the edges of the screen when the player takes a blow, fading out by itself. The middle of
## the screen stays clear (the fight is there). With "Reduce flashes" on it is fainter.

const COLOR: Color = Color(0.8, 0.04, 0.02)
## Where the red starts, from the middle (0) to the edge (1).
const CLEAR_SHARE: float = 0.5
const LIGHT_ALPHA: float = 0.5
const HEAVY_ALPHA: float = 0.85
const REDUCED_SHARE: float = 0.4
const FADE_SECONDS: float = 0.45
## A scratch (PlayerStagger.graze) shows this share of the light red: at the full light red a
## 5-damage scratch washed a third of the screen orange (review of 13/12). Claude's number.
const GRAZE_SHARE: float = 0.4

var _edge: TextureRect = TextureRect.new()
var _fade: Tween


func _ready() -> void:
	var colors: Gradient = Gradient.new()
	var texture: GradientTexture2D = GradientTexture2D.new()

	colors.offsets = PackedFloat32Array([CLEAR_SHARE, 1.0])
	colors.colors = PackedColorArray([Color(COLOR, 0.0), COLOR])
	texture.gradient = colors
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_edge.texture = texture
	_edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge.stretch_mode = TextureRect.STRETCH_SCALE
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.modulate.a = 0.0
	add_child(_edge)
	visible = false


static func alpha_for(is_heavy: bool, is_reduced: bool) -> float:
	return (HEAVY_ALPHA if is_heavy else LIGHT_ALPHA) * (REDUCED_SHARE if is_reduced else 1.0)


## How red the edges are now, 0 to 1.
func strength() -> float:
	return _edge.modulate.a if visible else 0.0


func flash(is_heavy: bool, share: float = 1.0) -> void:
	var is_reduced: bool = GameSettings.chosen_option(GameSettings.Setting.REDUCE_FLASHES) == 1

	if _fade != null:
		_fade.kill()

	visible = true
	_edge.modulate.a = alpha_for(is_heavy, is_reduced) * share
	# In real seconds: the hit stop of the same blow must not hold the red on the screen.
	_fade = create_tween().set_ignore_time_scale()
	_fade.tween_property(_edge, "modulate:a", 0.0, FADE_SECONDS)
	_fade.tween_callback(hide)
