class_name SpellDial
extends RadialDial
## The wheel of spells as the owner approved it on 2026-12-29 ("A roleta ficou bem melhor"): one
## medallion for each spell on a ring, the great ones over the quick ones, and in the middle all
## there is to say of the one he points at. Pips under a medallion are its levels, the blue drop
## says there is no mana for it, the padlock which Intelligence it asks for. Drawing and pointing
## only, as RadialDial; what each spell is and costs is asked of SpellWheel. Laid out for a screen
## 1080 high and scaled to the one there is. Numbers of Claude.

const SCREEN: float = 1080.0
const RING: float = 318.0
const SEAL: float = 56.0
const HEART: float = 184.0
const RIM: float = SEAL + 22.0
const LIT_GROWTH: float = 1.24
const GOLD: Color = Color(0.847, 0.741, 0.522)
const INK: Color = Color(0.047, 0.043, 0.071)
const PAPER: Color = Color(0.965, 0.933, 0.867)
const MANA: Color = Color(0.353, 0.635, 1.0)
const LACKING: Color = Color(1.0, 0.4, 0.34)
const LOCKED: Color = Color(0.557, 0.541, 0.58)
const SPENT_PIP: Color = Color(0.36, 0.35, 0.4)
## The ink of the icon of Eclipse is white: its medallion is of this colour.
const LEGEND: Color = Color(0.663, 0.549, 1.0)
const LETTER_GAP: float = 3.0
## The bar of mana along the bottom of the middle: where it starts and how far it goes (rad).
const BAR_START: float = PI * 0.5 + 0.86
const BAR_SPAN: float = 1.72
const BAR_WIDTH: float = 11.0
const OPEN_SECONDS: float = 0.12

var wheel: SpellWheel

var _bold: FontVariation = _weighted(850)
var _soft: FontVariation = _weighted(650)
var _glow: GradientTexture2D = _round([0.0, 0.35, 1.0], [0.95, 0.38, 0.0])
var _dome: GradientTexture2D = _round([0.0, 0.7, 1.0], [0.5, 0.2, 0.0])
var _veil: GradientTexture2D = _round([0.0, 0.5, 0.78, 1.0], [0.78, 0.66, 0.3, 0.0])
var _tag: StyleBoxFlat = StyleBoxFlat.new()
var _shown_mana: int = -1
var _opening: Tween


func _ready() -> void:
	super()
	_tag.bg_color = INK
	_tag.border_color = Color(LOCKED, 0.8)
	_tag.set_border_width_all(1)
	_tag.set_corner_radius_all(10)
	visibility_changed.connect(_fade_in)


## His mana comes back while he chooses.
func _process(_delta: float) -> void:
	if visible and roundi(wheel.facts().mana().x) != _shown_mana:
		queue_redraw()


func _fade_in() -> void:
	if not visible:
		return

	if _opening != null:
		_opening.kill()

	modulate.a = 0.0
	_opening = create_tween()
	_opening.tween_property(self, ^"modulate:a", 1.0, OPEN_SECONDS)


func _draw() -> void:
	var fit: float = size.y / SCREEN

	_shown_mana = roundi(wheel.facts().mana().x)
	# From here on (0, 0) is the middle of the screen.
	_turn(Vector2.ZERO, 0.0, fit)
	_stamp(_veil, Vector2.ZERO, 640.0, Color(0.02, 0.02, 0.05))
	_draw_ring(fit)

	if selected_index >= 0:
		_draw_beam(selected_index)

	_draw_heart()

	for index in names.size():
		if index != selected_index:
			_draw_seal(index)

	if selected_index >= 0:
		_draw_seal(selected_index)


## The track of the medallions, parted where the great spells end and the quick ones begin.
func _draw_ring(fit: float) -> void:
	var slice: float = TAU / names.size()

	for group in groups():
		var from: float = -PI * 0.5 + (group.x - 0.5) * slice + 0.05
		var to: float = -PI * 0.5 + (group.y + 0.5) * slice - 0.05

		draw_arc(Vector2.ZERO, RING, from, to, 96, Color(GOLD, 0.5), 2.0, true)
		draw_arc(Vector2.ZERO, RING + RIM, from, to, 96, Color(GOLD, 0.75), 2.5, true)
		draw_arc(Vector2.ZERO, RING + RIM + 6.0, from, to, 96, Color(GOLD, 0.25), 1.0, true)

		for edge: float in [from, to]:
			_draw_diamond(Vector2.from_angle(edge) * (RING + RIM), 6.0, GOLD)

		_draw_diamond(_way(group.y + 0.5) * RING, 10.0, GOLD)
		_draw_diamond(_way(group.y + 0.5) * RING, 5.5, INK)
		_draw_curved(
			"QUICK  SPELLS" if _is_quick(group.x) else "GREAT  SPELLS",
			_way((group.x + group.y) * 0.5).angle(),
			fit
		)


## First and last spell of each run of the same kind, in the order they are round the wheel.
func groups() -> Array[Vector2i]:
	var found: Array[Vector2i] = []

	for index in names.size():
		if index == 0 or _is_quick(index) != _is_quick(index - 1):
			found.append(Vector2i(index, index))
		else:
			found[-1].y = index

	return found


## Written along the ring, upright on whichever side it is.
func _draw_curved(text: String, middle: float, fit: float) -> void:
	var is_under: bool = sin(middle) > 0.0
	var side: float = -1.0 if is_under else 1.0
	var reach: float = RING + RIM + (32.0 if is_under else 20.0)
	var font: Font = _face()
	var walked: float = 0.0

	for letter in text:
		walked -= (_width(letter, font, 22) + LETTER_GAP) * 0.5

	for letter in text:
		var own: float = _width(letter, font, 22)
		var here: float = middle + side * (walked + own * 0.5) / reach

		_turn(Vector2.from_angle(here) * reach, here + side * PI * 0.5, fit)
		draw_string(font, Vector2(-own * 0.5, 0.0), letter, 0, -1, 22, Color(GOLD, 0.95))
		walked += own + LETTER_GAP

	_turn(Vector2.ZERO, 0.0, fit)


## Light from the middle to the one he points at.
func _draw_beam(index: int) -> void:
	var way: Vector2 = _way(index)
	var aside: Vector2 = way.orthogonal()
	var color: Color = _tint(index)

	draw_polygon(
		[
			way * HEART + aside * 26.0,
			way * HEART - aside * 26.0,
			way * RING - aside * SEAL * 1.15,
			way * RING + aside * SEAL * 1.15,
		],
		[Color(color, 0.0), Color(color, 0.0), Color(color, 0.42), Color(color, 0.42)]
	)
	_stamp(_glow, way * RING, SEAL * 2.5, Color(color, 0.62))


func _draw_seal(index: int) -> void:
	var spell: Node3D = wheel.spells[index]
	var is_lit: bool = index == selected_index
	var is_known: bool = wheel.knows(spell)
	var is_usable: bool = is_slice_available(index)
	var color: Color = _tint(index)
	var radius: float = SEAL * (LIT_GROWTH if is_lit else 1.0)
	var at: Vector2 = _way(index) * RING
	var rim: Color = Color(LOCKED, 0.5)

	if is_known:
		rim = Color(GOLD.lerp(color, 0.55), 1.0 if is_lit else 0.8)

	draw_circle(at + Vector2.DOWN * 5.0, radius + 5.0, Color(0, 0, 0, 0.45), true, -1.0, true)
	draw_circle(at, radius, INK, true, -1.0, true)

	if is_known:
		var shine: float = 0.6 if is_usable else 0.28

		_stamp(_dome, at, radius, Color(color, 0.95 if is_lit else shine))

	draw_circle(at, radius, rim, false, 4.5 if is_lit else 2.5, true)
	draw_circle(at, radius - 6.0, Color(rim, 0.35 if is_known else 0.15), false, 1.0, true)
	_draw_icon(index, at, radius * 1.56, is_known, is_usable)

	if not is_known:
		_draw_padlock(at + Vector2.UP * 3.0)
		_draw_tag(at + Vector2.DOWN * (radius - 2.0), "INT %d" % SpellFacts.intelligence_of(spell))
	elif not wheel.can_afford(spell):
		_draw_drop(at + Vector2(radius, -radius) * 0.72)

	if is_known and spell is EclipseSpell:
		for turn in 4:
			_draw_diamond(
				at + Vector2.from_angle(PI * 0.5 * turn) * (radius + 1.0), 7.0, color.lightened(0.4)
			)

	if is_known:
		_draw_pips(at + Vector2.DOWN * (radius + 1.0), wheel.facts().levels_of(spell), color)


func _draw_icon(index: int, at: Vector2, side: float, is_known: bool, is_usable: bool) -> void:
	var paint: Color = Color(1.0, 1.0, 1.0, 1.0 if index == selected_index else 0.94)

	if not is_known:
		paint = Color(0.55, 0.55, 0.62, 0.3)
	elif not is_usable:
		paint = Color(0.62, 0.68, 0.82, 0.55)

	if index < icons.size() and icons[index] != null:
		draw_texture_rect(
			icons[index], Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, paint
		)


## One for each level there is, lit up to the one he reached.
func _draw_pips(at: Vector2, levels: Vector2i, color: Color) -> void:
	if levels.y < 2:
		return

	for pip in levels.y:
		var spot: Vector2 = at + Vector2.RIGHT * (pip - (levels.y - 1) * 0.5) * 13.0

		_draw_diamond(spot, 6.5, INK)
		_draw_diamond(spot, 4.6, color.lightened(0.35) if pip < levels.x else SPENT_PIP)


func _draw_padlock(at: Vector2) -> void:
	draw_arc(at + Vector2.UP * 5.0, 10.0, PI, TAU, 24, PAPER, 4.0, true)
	draw_rect(Rect2(at + Vector2(-14.0, -4.0), Vector2(28.0, 21.0)), PAPER)
	draw_circle(at + Vector2.DOWN * 5.0, 3.2, INK, true, -1.0, true)


func _draw_drop(at: Vector2) -> void:
	draw_circle(at, 13.0, INK, true, -1.0, true)
	draw_circle(at, 13.0, MANA, false, 2.0, true)
	draw_circle(at + Vector2.DOWN * 2.0, 5.4, MANA, true, -1.0, true)
	draw_colored_polygon(
		[at + Vector2.UP * 8.0, at + Vector2.RIGHT * 4.6, at + Vector2.LEFT * 4.6], MANA
	)


func _draw_tag(at: Vector2, text: String) -> void:
	var wide: float = _width(text, _bold, 15) + 18.0

	draw_style_box(_tag, Rect2(at - Vector2(wide * 0.5, 11.0), Vector2(wide, 22.0)))
	_write(text, at + Vector2.DOWN * 5.5, 15, PAPER, _bold)


## The middle: what the one he points at is, asks and costs.
func _draw_heart() -> void:
	var color: Color = _tint(selected_index) if selected_index >= 0 else GOLD

	draw_circle(Vector2.ZERO, HEART, Color(INK, 0.8), true, -1.0, true)
	_stamp(_dome, Vector2.ZERO, HEART, Color(color, 0.2))
	draw_circle(Vector2.ZERO, HEART, Color(GOLD, 0.85), false, 2.5, true)
	draw_circle(Vector2.ZERO, HEART - 9.0, Color(GOLD, 0.25), false, 1.0, true)
	draw_line(Vector2(-70.0, -28.0), Vector2(70.0, -28.0), Color(GOLD, 0.55), 1.5, true)
	_draw_diamond(Vector2.UP * 28.0, 5.0, GOLD)

	if selected_index < 0:
		_write("Spells", Vector2.UP * 48.0, 58, PAPER, _face())
		_write("Point at one", Vector2.DOWN * 8.0, 21, PAPER, _soft)
		_draw_mana(0.0, true)

		return

	var spell: Node3D = wheel.spells[selected_index]
	var way: Vector2 = _way(selected_index)
	var aside: Vector2 = way.orthogonal() * 9.0
	var title: String = names[selected_index]

	draw_colored_polygon(
		[way * (HEART + 23.0), way * (HEART - 4.0) + aside, way * (HEART - 4.0) - aside],
		color.lightened(0.25)
	)
	_write(_kind_of(spell), Vector2.UP * 98.0, 19, color.lightened(0.45), _face())
	_write(title, Vector2.UP * 48.0, _fitting(title, 58), PAPER, _face())
	_write_state(spell)
	_draw_mana(wheel.mana_cost(spell), wheel.can_afford(spell))


func _write_state(spell: Node3D) -> void:
	var note: String = wheel.spell_notes()[selected_index]

	if not wheel.knows(spell):
		_write(note, Vector2.DOWN * 8.0, 21, Color(1.0, 0.71, 0.61), _soft)
	elif wheel.can_afford(spell) and not wheel.can_use(spell):
		_write(SpellFacts.refusal_of(spell), Vector2.DOWN * 8.0, 21, Color(1.0, 0.71, 0.61), _soft)
	elif wheel.facts().levels_of(spell).y > 1:
		var parts: PackedStringArray = note.split(", ")

		_write(parts[0], Vector2.DOWN * 4.0, 22, PAPER, _soft)

		if parts.size() > 1:
			_write("%s Intelligence" % parts[1], Vector2.DOWN * 28.0, 16, Color(PAPER, 0.7), _soft)
	else:
		_write(cast_hint(spell), Vector2.DOWN * 8.0, 21, PAPER, _soft)


## Short action prompt shown in the wheel heart for single-level spells.
static func cast_hint(spell: Node3D) -> String:
	if spell is EclipseSpell:
		return "Black flame sword"

	if spell.has_method(&"draw_stroke"):
		return "Click to draw"

	return "Hold to charge"


## His mana, and at its end what the spell takes of it, or in red what is missing for it.
func _draw_mana(cost: float, is_paid: bool) -> void:
	var mana: Vector2 = wheel.facts().mana()
	var have: float = clampf(mana.x / mana.y, 0.0, 1.0)
	var takes: float = clampf(cost / mana.y, 0.0, 1.0)

	_draw_bar(0.0, 1.0, Color(1.0, 1.0, 1.0, 0.13))
	_draw_bar(0.0, have, MANA)

	if is_paid:
		_draw_bar(maxf(have - takes, 0.0), have, Color(0.84, 0.925, 1.0))
	else:
		_draw_bar(have, takes, Color(LACKING, 0.85))

	if cost > 0.0:
		_write(
			"%d mana" % roundi(cost),
			Vector2.DOWN * 74.0,
			24,
			Color(0.75, 0.88, 1.0) if is_paid else Color(1.0, 0.6, 0.53),
			_bold
		)

	_write("You have %d" % _shown_mana, Vector2.DOWN * 98.0, 16, Color(PAPER, 0.62), _soft)


func _draw_bar(from: float, to: float, color: Color) -> void:
	if to - from > 0.001:
		draw_arc(
			Vector2.ZERO,
			HEART - 22.0,
			BAR_START - BAR_SPAN * from,
			BAR_START - BAR_SPAN * to,
			64,
			color,
			BAR_WIDTH,
			true
		)


func _is_quick(index: int) -> bool:
	return wheel.spells[index] is QuickSpell


func _kind_of(spell: Node3D) -> String:
	if spell is EclipseSpell:
		return "LEGENDARY"

	return "QUICK SPELL" if spell is QuickSpell else "GREAT SPELL"


func _tint(index: int) -> Color:
	return LEGEND if wheel.spells[index] is EclipseSpell else colors[index]


func _way(index: float) -> Vector2:
	return Vector2.from_angle(-PI * 0.5 + TAU * index / names.size())


func _turn(at: Vector2, angle: float, fit: float) -> void:
	draw_set_transform(size * 0.5 + at * fit, angle, Vector2.ONE * fit)


func _stamp(texture: Texture2D, at: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(
		texture, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color
	)


func _draw_diamond(at: Vector2, reach: float, color: Color) -> void:
	draw_colored_polygon(
		[
			at + Vector2.UP * reach,
			at + Vector2.RIGHT * reach,
			at + Vector2.DOWN * reach,
			at + Vector2.LEFT * reach,
		],
		color
	)


## The face of the game's own signs.
func _face() -> Font:
	return ThemeDB.fallback_font


func _width(text: String, font: Font, tall: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x


func _fitting(text: String, tall: int) -> int:
	while _width(text, _face(), tall) > HEART * 1.55:
		tall -= 1

	return tall


func _write(text: String, at: Vector2, tall: int, color: Color, font: Font) -> void:
	draw_string(
		font,
		at + Vector2.LEFT * _width(text, font, tall) * 0.5,
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		tall,
		color
	)


static func _weighted(weight: int) -> FontVariation:
	var font: FontVariation = FontVariation.new()

	font.base_font = VitalsHud.FONT
	font.variation_opentype = {
		TextServerManager.get_primary_interface().name_to_tag("wght"): weight
	}

	return font


## A round spot of white, as see-through at each distance from its middle as told.
static func _round(at: PackedFloat32Array, strengths: PackedFloat32Array) -> GradientTexture2D:
	var texture: GradientTexture2D = GradientTexture2D.new()
	var colors: PackedColorArray = []

	for strength in strengths:
		colors.append(Color(1.0, 1.0, 1.0, strength))

	texture.gradient = Gradient.new()
	texture.gradient.offsets = at
	texture.gradient.colors = colors
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 512
	texture.height = 512

	return texture
