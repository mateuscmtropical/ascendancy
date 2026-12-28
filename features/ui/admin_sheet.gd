class_name AdminSheet
extends Control
## How the admin panel looks: a night sheet with a gold frame, a name band, the sections and the
## keys at the foot, gold motes rising behind it all. Containers lay everything out, so the sheet
## is as big as its words ask: a long word breaks the line, and what does not fit the window
## scrolls between the band and the keys (the owner, 28/12: the letters ran out of the panel). Like
## the other screens it follows the height of the window, but its words never get smaller than
## MIN_SCALE.

const REFERENCE_HEIGHT: float = 1080.0
const MIN_SCALE: float = 0.7
## The least width of the sheet and what it leaves around it, at the reference size (px).
const WIDTH: float = 560.0
const MARGIN: float = 40.0
const FOOT_MARGIN: float = 14.0
## The hero's bars (VitalsHud), at the top left, stay in sight: they show what the panel does.
const BARS_HEIGHT: float = 116.0
const SIDE: int = 28
const ROW_HEIGHT: float = 46.0
const TEXT_SIZE: int = 22
const SMALL_SIZE: int = 17
const TITLE_SIZE: int = 36
const BAR_HEIGHT: float = 8.0
const STEP_SIDE: float = 40.0
const FIELD_WIDTH: float = 124.0
const NAME_WIDTH: float = 152.0
const NIGHT: Color = Color(0.075, 0.085, 0.135, 0.97)
const CARD: Color = Color(1.0, 1.0, 1.0, 0.045)
const FIELD_BACK: Color = Color(0.0, 0.0, 0.0, 0.38)
const FIELD_TYPING: Color = Color(0.91, 0.71, 0.3, 0.24)
const TEXT: Color = Color("f1eadc")
const FAINT: Color = Color("b3b0ab")
const GOLD: Color = Color("e8b64c")
const PALE_GOLD: Color = Color("ffe9b0")
const BAND_DARK: Color = Color("4b2f1f")
const BAND_LIGHT: Color = Color("9c6129")
const TOOL: Color = Color("232942")
const TOOL_HOVER: Color = Color("35405f")
const TOOL_ON: Color = Color("8a5a22")
const MOTES: int = 44
const MOTES_LIT: int = 110
const BURST_GRAINS: int = 26
const POP_SECONDS: float = 0.22

static var _mote: GradientTexture2D
static var _band: GradientTexture2D
static var _fonts: Dictionary[int, FontVariation] = {}

var _frame: PanelContainer = PanelContainer.new()
var _frame_style: StyleBoxFlat = StyleBoxFlat.new()
var _scroll: ScrollContainer = ScrollContainer.new()
var _content: VBoxContainer = VBoxContainer.new()
var _head: PanelContainer = PanelContainer.new()
var _foot: PanelContainer = PanelContainer.new()
var _motes: CPUParticles2D = CPUParticles2D.new()
## Row name → its bar.
var _bars: Dictionary[String, ProgressBar] = {}
var _section: VBoxContainer
var _pop: Tween


func _init() -> void:
	var stack: VBoxContainer = VBoxContainer.new()
	var inset: MarginContainer = MarginContainer.new()
	var veil: Control = Control.new()

	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_style.bg_color = NIGHT
	_frame_style.border_color = GOLD
	_frame_style.set_border_width_all(2)
	_frame_style.set_corner_radius_all(14)
	# The name band is a gradient, square at the corners.
	_frame_style.corner_radius_top_left = 2
	_frame_style.corner_radius_top_right = 2
	_frame_style.set_content_margin_all(2.0)
	_frame_style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	_frame_style.shadow_size = 26
	_frame.add_theme_stylebox_override(&"panel", _frame_style)
	_frame.custom_minimum_size.x = WIDTH
	add_child(_frame)
	# The motes stay inside the sheet, behind the words.
	veil.clip_contents = true
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(veil)
	_light_motes(_motes)
	veil.add_child(_motes)
	stack.add_theme_constant_override(&"separation", 0)
	_frame.add_child(stack)
	stack.add_child(_head)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(_scroll)
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override(&"margin_left", SIDE)
	inset.add_theme_constant_override(&"margin_right", SIDE)
	inset.add_theme_constant_override(&"margin_top", 14)
	inset.add_theme_constant_override(&"margin_bottom", 14)
	_scroll.add_child(inset)
	_content.add_theme_constant_override(&"separation", 14)
	inset.add_child(_content)
	stack.add_child(_foot)
	inset.minimum_size_changed.connect(fit, CONNECT_DEFERRED)
	_frame.resized.connect(_spread_motes)


func _ready() -> void:
	get_viewport().size_changed.connect(fit)
	fit()


## The name band: the title and, under it, what the panel is for.
func set_title(title: String, about: String) -> void:
	var style: StyleBoxTexture = StyleBoxTexture.new()
	var words: VBoxContainer = VBoxContainer.new()
	var name_label: Label = _label(title, TITLE_SIZE, PALE_GOLD, 900)

	style.texture = _band_texture()
	style.content_margin_left = SIDE
	style.content_margin_right = SIDE
	style.content_margin_top = 10.0
	style.content_margin_bottom = 12.0
	_head.add_theme_stylebox_override(&"panel", style)
	name_label.add_theme_color_override(&"font_shadow_color", Color(0.0, 0.0, 0.0, 0.45))
	name_label.add_theme_constant_override(&"shadow_offset_y", 2)
	words.add_theme_constant_override(&"separation", -4)
	words.add_child(name_label)
	words.add_child(_wrapped(about, SMALL_SIZE, Color(PALE_GOLD, 0.85)))
	_head.add_child(words)


## The keys at the foot, each [[keys], words]; they go to another line when they do not fit.
func set_keys(hints: Array[Array]) -> void:
	var flow: HFlowContainer = HFlowContainer.new()
	var style: StyleBoxFlat = InventoryStyle.box(Color(0.0, 0.0, 0.0, 0.35), 0)

	style.set_content_margin_all(10.0)
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	_foot.add_theme_stylebox_override(&"panel", style)
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override(&"h_separation", 22)
	flow.add_theme_constant_override(&"v_separation", 6)

	for hint in hints:
		var keys: HBoxContainer = InventoryStyle.key_hint(hint[0], hint[1], SMALL_SIZE, TEXT)

		for words: Label in keys.get_children():
			words.add_theme_font_override(&"font", _font(800))

		flow.add_child(keys)

	_foot.add_child(flow)


## What is added next goes in a card under this name.
func add_section(title: String) -> void:
	var part: VBoxContainer = VBoxContainer.new()
	var line: HBoxContainer = HBoxContainer.new()
	var card: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = InventoryStyle.box(CARD, 10)
	var rule: TextureRect = TextureRect.new()

	part.add_theme_constant_override(&"separation", 6)
	line.add_theme_constant_override(&"separation", 12)
	line.add_child(_diamond())
	line.add_child(_label(title, SMALL_SIZE, GOLD, 900))
	rule.texture = _rule_texture()
	rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rule.custom_minimum_size.y = 2.0
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(rule)
	part.add_child(line)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	card.add_theme_stylebox_override(&"panel", style)
	part.add_child(card)
	_section = VBoxContainer.new()
	_section.add_theme_constant_override(&"separation", 6)
	card.add_child(_section)
	_content.add_child(part)


## A value: its name, a bar if it has a top to reach, − and + around the number.
func add_row(
	row: String, field: NumberField, minus: Button, plus: Button, ink: Color, has_bar: bool
) -> void:
	var line: HBoxContainer = HBoxContainer.new()
	var name_label: Label = _wrapped(row, TEXT_SIZE, TEXT, 800)

	line.custom_minimum_size.y = ROW_HEIGHT
	line.add_theme_constant_override(&"separation", 8)
	name_label.custom_minimum_size.x = NAME_WIDTH
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(name_label)

	if has_bar:
		_bars[row] = _bar(ink)
		line.add_child(_bars[row])
	else:
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_dress_field(field)
	_dress_button(minus, TOOL, TOOL_HOVER, 20)
	_dress_button(plus, TOOL, TOOL_HOVER, 20)

	for button: Button in [minus, plus]:
		button.custom_minimum_size = Vector2(STEP_SIDE, STEP_SIDE)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	line.add_child(minus)
	line.add_child(field)
	line.add_child(plus)
	_section.add_child(line)


## Buttons side by side, as wide as each other.
func add_tools(tools: Array[Button]) -> void:
	var line: HBoxContainer = HBoxContainer.new()

	line.add_theme_constant_override(&"separation", 10)

	for tool in tools:
		_dress_button(tool, TOOL, TOOL_HOVER, 10)
		tool.custom_minimum_size.y = ROW_HEIGHT
		tool.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tool.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tool.pressed.connect(_spark.bind(tool))
		line.add_child(tool)

	_section.add_child(line)


## The bar of row filled to share (0 to 1).
func show_share(row: String, share: float) -> void:
	if _bars.has(row):
		_bars[row].value = share


## A tool that stays on: gold while it is, and the whole frame shines with it.
func light_up(tool: Button, is_on: bool) -> void:
	_dress_button(tool, TOOL_ON if is_on else TOOL, GOLD if is_on else TOOL_HOVER, 10)
	_frame_style.border_color = PALE_GOLD if is_on else GOLD
	_frame_style.shadow_color = Color(GOLD, 0.55) if is_on else Color(0.0, 0.0, 0.0, 0.5)
	_motes.amount = MOTES_LIT if is_on else MOTES


## Grows into place as it opens.
func pop_in() -> void:
	fit()

	if _pop != null:
		_pop.kill()

	_frame.pivot_offset = _frame.size * 0.5
	_frame.scale = Vector2.ONE * 0.94
	_frame.modulate.a = 0.0
	_pop = _frame.create_tween().set_parallel(true)
	(
		_pop
		. tween_property(_frame, ^"scale", Vector2.ONE, POP_SECONDS)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)
	_pop.tween_property(_frame, ^"modulate:a", 1.0, POP_SECONDS * 0.6)


## As tall as its words, up to what the window has; the rest scrolls.
func fit() -> void:
	if not is_inside_tree():
		return

	var window: Vector2 = get_viewport().get_visible_rect().size
	var grown: float = maxf(window.y / REFERENCE_HEIGHT, MIN_SCALE)
	var inset: Control = _scroll.get_child(0)
	var fixed: float
	var top: float
	var room: float

	# A narrow window: smaller words before words outside.
	grown = minf(grown, window.x / (_frame.get_combined_minimum_size().x + MARGIN))
	scale = Vector2.ONE * grown
	fixed = _head.get_combined_minimum_size().y + _foot.get_combined_minimum_size().y + 4.0
	top = BARS_HEIGHT * window.y / REFERENCE_HEIGHT / grown
	room = window.y / grown - top - FOOT_MARGIN - fixed
	_scroll.custom_minimum_size.y = clampf(inset.get_combined_minimum_size().y, 0.0, room)
	_frame.reset_size()
	_frame.position = Vector2(
		minf(MARGIN, (window.x / grown - _frame.size.x) * 0.5),
		maxf(top, (window.y / grown - _frame.size.y) * 0.5)
	)


func _spread_motes() -> void:
	_motes.position = Vector2(_frame.size.x * 0.5, _frame.size.y)
	_motes.emission_rect_extents = Vector2(_frame.size.x * 0.5, 10.0)


func _light_motes(motes: CPUParticles2D) -> void:
	motes.texture = _mote_texture()
	motes.material = _adding()
	motes.amount = MOTES
	motes.lifetime = 7.0
	motes.preprocess = 7.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.direction = Vector2.UP
	motes.spread = 16.0
	motes.gravity = Vector2.ZERO
	motes.initial_velocity_min = 45.0
	motes.initial_velocity_max = 130.0
	motes.scale_amount_min = 0.12
	motes.scale_amount_max = 0.6
	motes.color = Color(PALE_GOLD, 0.8)
	motes.color_ramp = _fading()


## A burst of gold where the button was pressed.
func _spark(tool: Button) -> void:
	var sparks: CPUParticles2D = CPUParticles2D.new()

	sparks.texture = _mote_texture()
	sparks.material = _adding()
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.amount = BURST_GRAINS
	sparks.lifetime = 0.6
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = tool.size * Vector2(0.45, 0.3)
	sparks.direction = Vector2.UP
	sparks.spread = 70.0
	sparks.gravity = Vector2(0.0, 260.0)
	sparks.initial_velocity_min = 60.0
	sparks.initial_velocity_max = 190.0
	sparks.scale_amount_min = 0.1
	sparks.scale_amount_max = 0.4
	sparks.color = PALE_GOLD
	sparks.color_ramp = _fading()
	sparks.position = tool.size * 0.5
	sparks.finished.connect(sparks.queue_free)
	tool.add_child(sparks)
	sparks.emitting = true


## The font has no such sign: a little square on its corner.
static func _diamond() -> Control:
	var place: Control = Control.new()
	var square: ColorRect = ColorRect.new()

	place.custom_minimum_size = Vector2(12.0, 12.0)
	place.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	square.color = GOLD
	square.size = Vector2(9.0, 9.0)
	square.position = Vector2(1.5, 1.5)
	square.pivot_offset = Vector2(4.5, 4.5)
	square.rotation = PI / 4.0
	place.add_child(square)

	return place


func _bar(ink: Color) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	var fill: StyleBoxFlat = InventoryStyle.box(ink, 4)

	fill.shadow_color = Color(ink, 0.35)
	fill.shadow_size = 5
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(60.0, BAR_HEIGHT)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override(&"background", InventoryStyle.box(Color(1, 1, 1, 0.1), 4))
	bar.add_theme_stylebox_override(&"fill", fill)

	return bar


func _dress_field(field: NumberField) -> void:
	var rest: StyleBoxFlat = InventoryStyle.box(FIELD_BACK, 8)
	var typing: StyleBoxFlat = InventoryStyle.box(FIELD_TYPING, 8)

	typing.border_color = GOLD
	typing.set_border_width_all(2)
	field.custom_minimum_size = Vector2(FIELD_WIDTH, STEP_SIDE)
	field.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	field.add_theme_font_override(&"font", _font(900))
	field.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	field.add_theme_color_override(&"font_color", PALE_GOLD)
	field.add_theme_stylebox_override(&"normal", rest)
	field.add_theme_stylebox_override(&"focus", typing)


func _dress_button(button: Button, color: Color, hover: Color, radius: int) -> void:
	for state: Array in [[&"normal", color], [&"hover", hover], [&"pressed", GOLD.darkened(0.25)]]:
		var style: StyleBoxFlat = InventoryStyle.box(state[1], radius)

		style.border_color = Color(GOLD, 0.45 if state[0] == &"normal" else 1.0)
		style.set_border_width_all(1)
		style.border_width_bottom = 2
		style.content_margin_left = 10.0
		style.content_margin_right = 10.0
		style.content_margin_top = 6.0
		style.content_margin_bottom = 6.0
		button.add_theme_stylebox_override(state[0], style)

	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override(&"font", _font(800))
	button.add_theme_font_size_override(&"font_size", TEXT_SIZE)

	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		button.add_theme_color_override(state, TEXT if state == &"font_color" else Color.WHITE)


static func _label(text: String, size: int, ink: Color, weight: int = 700) -> Label:
	var words: Label = InventoryStyle.label(text, size, ink, weight)

	words.add_theme_font_override(&"font", _font(weight))

	return words


## The inventory's font, but a copy: that one is shared, and the level banner spaced out its
## letters for every other screen too, which is what pushed the words out of here.
static func _font(weight: int) -> FontVariation:
	if not _fonts.has(weight):
		_fonts[weight] = InventoryStyle.font(weight).duplicate()
		_fonts[weight].spacing_glyph = 0

	return _fonts[weight]


## Words that break the line instead of leaving the sheet.
static func _wrapped(text: String, size: int, ink: Color, weight: int = 700) -> Label:
	var words: Label = _label(text, size, ink, weight)

	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	return words


static func _adding() -> CanvasItemMaterial:
	var adding: CanvasItemMaterial = CanvasItemMaterial.new()

	adding.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	return adding


static func _fading() -> Gradient:
	var fading: Gradient = Gradient.new()

	fading.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	fading.colors = PackedColorArray(
		[Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)]
	)

	return fading


static func _mote_texture() -> GradientTexture2D:
	if _mote == null:
		var glow: Gradient = Gradient.new()

		glow.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		glow.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
		_mote = GradientTexture2D.new()
		_mote.width = 32
		_mote.height = 32
		_mote.gradient = glow
		_mote.fill = GradientTexture2D.FILL_RADIAL
		_mote.fill_from = Vector2(0.5, 0.5)
		_mote.fill_to = Vector2(1.0, 0.5)

	return _mote


static func _band_texture() -> GradientTexture2D:
	if _band == null:
		_band = _across(BAND_LIGHT, BAND_DARK)

	return _band


static func _rule_texture() -> GradientTexture2D:
	return _across(Color(GOLD, 0.8), Color(GOLD, 0.0))


static func _across(from: Color, to: Color) -> GradientTexture2D:
	var ramp: Gradient = Gradient.new()
	var texture: GradientTexture2D = GradientTexture2D.new()

	ramp.set_color(0, from)
	ramp.set_color(1, to)
	texture.gradient = ramp

	return texture
