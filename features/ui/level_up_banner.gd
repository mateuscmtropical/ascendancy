class_name LevelUpBanner
extends Control
## The banner at the top of the screen when the hero levels up ("LEVEL UP", "Level 2" and the key
## that opens LevelUpNotice's panel): it pops in, holds and goes by itself.

## Where it sits on a 1080 screen, how big it is, and how long it shows.
const TOP: float = 150.0
const SIZE: Vector2 = Vector2(900.0, 210.0)
const IN_SECONDS: float = 0.3
const HOLD_SECONDS: float = 2.6
const OUT_SECONDS: float = 0.7
const START_SCALE: float = 0.88
const SHADE_ALPHA: float = 0.28
## Sizes of the banner's lines at 1080p: the event's name first, the level under it, the key last
## (Claude's numbers, the owner did not pick them).
const TITLE_SIZE: int = 66
const LEVEL_SIZE: int = 40
const HINT_SIZE: int = 26
const RULE_WIDTH: float = 170.0
const RULE_GAP: float = 255.0
const OUTLINE: Color = Color(0.1, 0.07, 0.03, 0.85)

var _level: Label = InventoryStyle.label("", LEVEL_SIZE, InventoryStyle.CREAM, 900)
var _fade: Tween


## The big line ("Level 2").
func level_text() -> String:
	return _level.text


## The banner at the top of the screen: "LEVEL UP" in gold over the new level, between two gold
## rules, on a soft dark shade that keeps it readable over a bright sky; the key that opens the
## panel under it.
func _ready() -> void:
	var shade: TextureRect = TextureRect.new()
	var kicker: Label = InventoryStyle.label("LEVEL UP", TITLE_SIZE, LevelUpNotice.BADGE_GOLD, 900)
	var hint: HBoxContainer = InventoryStyle.key_hint(
		[InputHints.key_of(LevelUpNotice.TOGGLE_ACTION)],
		"to choose what grows",
		HINT_SIZE,
		InventoryStyle.CREAM
	)
	var kicker_font: FontVariation = InventoryStyle.font(900).duplicate() as FontVariation

	position = Vector2((LevelUpNotice.REFERENCE_SIZE.x - SIZE.x) * 0.5, TOP)
	size = SIZE
	pivot_offset = SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	shade.texture = _shade_texture()
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.size = SIZE
	add_child(shade)
	kicker_font.spacing_glyph = 8
	kicker.add_theme_font_override(&"font", kicker_font)
	_add_line(kicker, 4.0, 88.0)
	_add_line(_level, 92.0, 54.0)
	hint.position = Vector2(0.0, 158.0)
	hint.size = Vector2(SIZE.x, 44.0)
	add_child(hint)

	for side: float in [-1.0, 1.0]:
		_add_rule(side)


func _add_line(line: Label, top: float, height: float) -> void:
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.position = Vector2(0.0, top)
	line.size = Vector2(SIZE.x, height)
	line.add_theme_color_override(&"font_outline_color", OUTLINE)
	line.add_theme_constant_override(&"outline_size", 10)
	add_child(line)


## A gold rule beside "LEVEL UP", fading out away from the middle.
func _add_rule(side: float) -> void:
	var rule: TextureRect = TextureRect.new()
	var ramp: Gradient = Gradient.new()
	var texture: GradientTexture2D = GradientTexture2D.new()
	var gold: Color = LevelUpNotice.BADGE_GOLD

	ramp.set_color(0, Color(gold, 0.0) if side < 0.0 else gold)
	ramp.set_color(1, gold if side < 0.0 else Color(gold, 0.0))
	texture.gradient = ramp
	texture.width = 64
	texture.height = 2
	rule.texture = texture
	rule.stretch_mode = TextureRect.STRETCH_SCALE
	rule.size = Vector2(RULE_WIDTH, 2.0)
	rule.position = Vector2(
		SIZE.x * 0.5 + (RULE_GAP if side > 0.0 else -RULE_GAP - RULE_WIDTH), 48.0
	)
	add_child(rule)


## Dark in the middle, clear at every edge.
static func _shade_texture() -> GradientTexture2D:
	var ramp: Gradient = Gradient.new()
	var texture: GradientTexture2D = GradientTexture2D.new()

	ramp.set_color(0, Color(0.0, 0.0, 0.0, SHADE_ALPHA))
	ramp.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	texture.gradient = ramp
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 32

	return texture


## The banner pops in, holds and goes by itself; a second level while it shows restarts it.
func show_level(new_level: int) -> void:
	if _fade != null:
		_fade.kill()

	_level.text = "Level %d" % new_level
	visible = true
	modulate.a = 0.0
	scale = Vector2.ONE * START_SCALE
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 1.0, IN_SECONDS)
	(
		_fade
		. parallel()
		. tween_property(self, "scale", Vector2.ONE, IN_SECONDS)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)
	_fade.tween_interval(HOLD_SECONDS)
	_fade.tween_property(self, "modulate:a", 0.0, OUT_SECONDS)
	_fade.tween_callback(hide)
