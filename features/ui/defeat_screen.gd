class_name DefeatScreen
extends CanvasLayer
## The player's fall on the screen and in the ear. PlayerCombat says when; here only the picture
## and the sound, in four steps:
## 1. begin(): at the killing blow a deep toll rings (the town bell, pitched down).
## 2. darken(): while the body goes down the world loses its colour and dims to DIM_ALPHA; only
##    then a dark band crosses the upper third of the screen (above the body) and the words of
##    defeat rise in it, growing slowly while they show.
## 3. Still inside darken(): band and words go out while the screen goes fully black, so the
##    words never show over the town the body is moved to.
## 4. clear(): the picture clears on the town with no words, and a small line says where the
##    player woke; the toll fades with it.
## Every step fits in the DARK_BY_SECONDS after darken() starts (PlayerCombat moves the body at
## RESPAWN_SECONDS, which the death test pins).

const WORDS: String = "YOU FELL"
## Deep red, no bright edge; a soft dark halo only keeps it off the band.
const INK: Color = Color("9c1f17")
const HALO: Color = Color(0.0, 0.0, 0.0, 0.6)
## A serif already in the project (art/fonts, OFL), for the words and the wake line alike.
const WORDS_FONT: FontFile = preload("res://art/fonts/IMFellEnglishSC.ttf")
const WOKE_FONT: FontFile = preload("res://art/fonts/IMFellEnglish-Regular.ttf")
const WOKE_INK: Color = Color("e6dccb")
## Sizes at a 1080-pixel-tall screen; other heights scale with the height.
const REFERENCE_HEIGHT: float = 1080.0
const FONT_SIZE: int = 120
const LETTER_GAP: int = 26
const HALO_SIZE: int = 18
const BAND_HEIGHT: float = 280.0
const BAND_ALPHA: float = 0.8
## The band's middle sits at this share of the screen height: above the body, which the camera
## keeps in the middle.
const BAND_CENTER_SHARE: float = 0.34
const WOKE_FONT_SIZE: int = 46
const WOKE_LETTER_GAP: int = 3
## The wake line sits this far above the bottom edge.
const WOKE_BOTTOM_MARGIN: float = 150.0
const WOKE_SIDE_MARGIN_SHARE: float = 0.07
## Step 2 and 3 timing, in seconds from darken(): dim, words in, hold, words out with the black.
const DIM_ALPHA: float = 0.6
const DIM_SECONDS: float = 0.3
const WORDS_IN_SECONDS: float = 0.4
const WORDS_HOLD_SECONDS: float = 1.15
const WORDS_OUT_SECONDS: float = 0.3
## The words grow from 1 to this scale while they show (a slow push, not a pop).
const WORDS_END_SCALE: float = 1.06
## How much colour is gone at each step of darkness (1 = grey already at DIM_ALPHA / this).
const GREY_PER_DARKNESS: float = 1.7
## Fully black this long after darken() (the sum of the steps above).
const DARK_BY_SECONDS: float = (
	DIM_SECONDS + WORDS_IN_SECONDS + WORDS_HOLD_SECONDS + WORDS_OUT_SECONDS
)
const CLEAR_SECONDS: float = 1.0
const WOKE_IN_SECONDS: float = 0.5
const WOKE_HOLD_SECONDS: float = 2.5
const WOKE_OUT_SECONDS: float = 0.8
const TOLL: AudioStream = preload("res://art/audio/church_bell.wav")
const TOLL_PITCH: float = 0.62
const TOLL_DB: float = -4.0
const TOLL_FADE_SECONDS: float = 1.5
const SILENT_DB: float = -60.0
## Over the bars, the toasts and the level-up badge; under the menus.
const LAYER: int = 9

## Greys and darkens the picture under it by its own alpha (0 clear, 1 black).
var _shade: ColorRect = ColorRect.new()
var _band: TextureRect = TextureRect.new()
var _words: Label = Label.new()
var _woke: Label = Label.new()
var _toll: AudioStreamPlayer = AudioStreamPlayer.new()
var _fade: Tween
var _woke_fade: Tween


func _ready() -> void:
	layer = LAYER
	_shade.color = Color.BLACK
	_shade.material = _grey_material()
	_shade.modulate.a = 0.0
	_band.texture = _band_texture()
	_band.stretch_mode = TextureRect.STRETCH_SCALE
	_band.modulate.a = 0.0
	_build_words()
	_build_woke()

	for part: Control in [_shade, _band, _words, _woke]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)

	_toll.stream = TOLL
	_toll.pitch_scale = TOLL_PITCH
	_toll.volume_db = TOLL_DB
	_toll.bus = &"Effects"
	add_child(_toll)
	get_viewport().size_changed.connect(_fit)
	_fit()
	visible = false


## How dark the screen is now, 0 to 1.
func darkness() -> float:
	return _shade.modulate.a if visible else 0.0


## How much of the words shows now, 0 to 1.
func words_shown() -> float:
	return _words.modulate.a if visible else 0.0


func is_toll_ringing() -> bool:
	return _toll.playing


## The killing blow: the toll rings; the picture stays clear (the fall is seen first).
func begin() -> void:
	_toll.volume_db = TOLL_DB
	_toll.play()


## Dims, shows the words on a dark band, then goes fully black as the words go out.
func darken() -> void:
	_restart_fade()
	_words.scale = Vector2.ONE
	_fade.tween_property(_shade, "modulate:a", DIM_ALPHA, DIM_SECONDS)
	_fade.tween_property(_band, "modulate:a", 1.0, WORDS_IN_SECONDS)
	_fade.parallel().tween_property(_words, "modulate:a", 1.0, WORDS_IN_SECONDS)
	_fade.tween_interval(WORDS_HOLD_SECONDS)
	# The slow push runs beside the steps, so it never stretches them.
	(
		_physics_tween()
		. tween_property(
			_words,
			"scale",
			Vector2.ONE * WORDS_END_SCALE,
			WORDS_IN_SECONDS + WORDS_HOLD_SECONDS + WORDS_OUT_SECONDS
		)
		. set_delay(DIM_SECONDS)
	)
	_fade.tween_property(_band, "modulate:a", 0.0, WORDS_OUT_SECONDS)
	_fade.parallel().tween_property(_words, "modulate:a", 0.0, WORDS_OUT_SECONDS)
	_fade.parallel().tween_property(_shade, "modulate:a", 1.0, WORDS_OUT_SECONDS)


## Clears on the town with no words; woke_at, if any, shows a moment at the bottom.
func clear(woke_at: String = "") -> void:
	_restart_fade()
	_band.modulate.a = 0.0
	_words.modulate.a = 0.0
	_fade.tween_property(_shade, "modulate:a", 0.0, CLEAR_SECONDS)
	_fade.parallel().tween_property(_toll, "volume_db", SILENT_DB, TOLL_FADE_SECONDS)
	_fade.tween_callback(_toll.stop)
	_show_woke(woke_at)


func _restart_fade() -> void:
	if _fade != null:
		_fade.kill()

	visible = true
	_fade = _physics_tween()


func _show_woke(woke_at: String) -> void:
	if _woke_fade != null:
		_woke_fade.kill()

	_woke.text = woke_at
	_woke.modulate.a = 0.0
	_woke_fade = _physics_tween()

	if not woke_at.is_empty():
		_woke_fade.tween_interval(CLEAR_SECONDS * 0.5)
		_woke_fade.tween_property(_woke, "modulate:a", 1.0, WOKE_IN_SECONDS)
		_woke_fade.tween_interval(WOKE_HOLD_SECONDS)
		_woke_fade.tween_property(_woke, "modulate:a", 0.0, WOKE_OUT_SECONDS)

	_woke_fade.tween_callback(_hide_when_clear)


## Fades run on the physics clock, the one PlayerCombat's fall timers count on: under load the
## idle and physics clocks drift apart, and the black must land before the body moves.
func _physics_tween() -> Tween:
	return create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)


## The layer goes away only once the shade is clear too (a new fall may have started).
func _hide_when_clear() -> void:
	if _shade.modulate.a <= 0.0:
		hide()


func _build_words() -> void:
	var font: FontVariation = FontVariation.new()

	font.base_font = WORDS_FONT
	font.spacing_glyph = LETTER_GAP
	_words.text = WORDS
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_theme_font_override(&"font", font)
	_words.add_theme_color_override(&"font_color", INK)
	_words.add_theme_color_override(&"font_shadow_color", HALO)
	_words.add_theme_constant_override(&"shadow_offset_x", 0)
	_words.add_theme_constant_override(&"shadow_offset_y", 0)
	_words.modulate.a = 0.0


func _build_woke() -> void:
	var font: FontVariation = FontVariation.new()

	_woke.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_woke.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_woke.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	font.base_font = WOKE_FONT
	font.spacing_glyph = WOKE_LETTER_GAP
	_woke.add_theme_font_override(&"font", font)
	_woke.add_theme_color_override(&"font_color", WOKE_INK)
	_woke.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.75))
	_woke.modulate.a = 0.0


## A full-screen pass that turns the picture grey and dark by COLOR.a (the shade's alpha): the
## world loses its colour as it dims, instead of turning a darker green.
static func _grey_material() -> ShaderMaterial:
	var shader: Shader = Shader.new()
	var material: ShaderMaterial = ShaderMaterial.new()

	shader.code = (
		"shader_type canvas_item;\n"
		+ "uniform sampler2D screen: hint_screen_texture, filter_linear;\n"
		+ "uniform float grey_per_darkness = 1.7;\n"
		+ "void fragment() {\n"
		+ "\tfloat darkness = COLOR.a;\n"
		+ "\tvec3 picture = texture(screen, SCREEN_UV).rgb;\n"
		+ "\tfloat light = dot(picture, vec3(0.299, 0.587, 0.114));\n"
		+ "\tpicture = mix(picture, vec3(light), clamp(darkness * grey_per_darkness, 0.0, 1.0));\n"
		+ "\tCOLOR = vec4(picture * (1.0 - darkness), 1.0);\n"
		+ "}\n"
	)
	material.shader = shader
	material.set_shader_parameter(&"grey_per_darkness", GREY_PER_DARKNESS)

	return material


## Black in the middle, clear at the top and bottom edges: the band has no hard line.
static func _band_texture() -> GradientTexture2D:
	var ramp: Gradient = Gradient.new()
	var texture: GradientTexture2D = GradientTexture2D.new()

	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	ramp.colors = PackedColorArray(
		[
			Color(0.0, 0.0, 0.0, 0.0),
			Color(0.0, 0.0, 0.0, BAND_ALPHA),
			Color(0.0, 0.0, 0.0, BAND_ALPHA),
			Color(0.0, 0.0, 0.0, 0.0),
		]
	)
	texture.gradient = ramp
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(0.0, 1.0)
	texture.width = 4
	texture.height = 64

	return texture


## Places and sizes every part for the screen now (sizes follow the height).
func _fit() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var scale: float = screen.y / REFERENCE_HEIGHT
	var band_height: float = BAND_HEIGHT * scale
	var words_font: FontVariation = _words.get_theme_font(&"font") as FontVariation
	var woke_font: FontVariation = _woke.get_theme_font(&"font") as FontVariation
	var side_margin: float = screen.x * WOKE_SIDE_MARGIN_SHARE

	_shade.position = Vector2.ZERO
	_shade.size = screen
	_band.position = Vector2(0.0, screen.y * BAND_CENTER_SHARE - band_height * 0.5)
	_band.size = Vector2(screen.x, band_height)
	_words.position = _band.position
	_words.size = _band.size
	_words.pivot_offset = _words.size * 0.5
	if words_font != null:
		words_font.spacing_glyph = roundi(LETTER_GAP * scale)
	_words.add_theme_font_size_override(&"font_size", roundi(FONT_SIZE * scale))
	_words.add_theme_constant_override(&"shadow_outline_size", roundi(HALO_SIZE * scale))
	if woke_font != null:
		woke_font.spacing_glyph = roundi(WOKE_LETTER_GAP * scale)
	_woke.position = Vector2(side_margin, screen.y - WOKE_BOTTOM_MARGIN * scale)
	_woke.size = Vector2(screen.x - side_margin * 2.0, WOKE_FONT_SIZE * 3.0 * scale)
	_woke.add_theme_font_size_override(&"font_size", roundi(WOKE_FONT_SIZE * scale))
	_woke.add_theme_constant_override(&"outline_size", roundi(8.0 * scale))
