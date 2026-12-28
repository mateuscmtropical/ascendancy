extends GutTest
## Dono, 28/12: "na tela de admin/GM as letras estão vazando para fora da modal". Todo texto do
## painel cabe no próprio botão ou rótulo, dentro do quadro, e o quadro cabe na janela; o que não
## couber na altura rola.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const WINDOWS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1024, 576), Vector2i(3440, 1440)
]
## Half a pixel of rounding.
const SLACK: float = 0.6

var _screen: SubViewport
var _panel: AdminPanel


func before_each() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()

	_screen = SubViewport.new()
	_screen.size = WINDOWS[0]
	add_child_autofree(_screen)
	_screen.add_child(player)
	_panel = player.get_node("AdminPanel")


func after_each() -> void:
	_panel.set_open(false)


func test_every_word_stays_inside_the_panel_in_every_window() -> void:
	for window in WINDOWS:
		await _open_in(window)

		for is_max: bool in [true, false]:
			_panel.set_everything(is_max)
			_panel.set_god_mode(is_max)
			await wait_process_frames(3)
			_check_words(window)


func test_the_panel_stays_inside_the_window() -> void:
	for window in WINDOWS:
		await _open_in(window)

		assert_true(
			Rect2(Vector2.ZERO, window).grow(SLACK).encloses(_frame().get_global_rect()),
			"%s: %s" % [window, _frame().get_global_rect()]
		)


## What does not fit is reached by scrolling, down to the last button.
func test_every_button_can_be_reached() -> void:
	for window in WINDOWS:
		await _open_in(window)

		for button: Button in _panel.find_children("*", "Button", true, false):
			var scroll: ScrollContainer = _scroll_over(button)

			if scroll != null:
				scroll.ensure_control_visible(button)
				await wait_process_frames(1)

			assert_true(
				Rect2(Vector2.ZERO, window).grow(SLACK).encloses(button.get_global_rect()),
				"%s: %s at %s" % [window, button.text, button.get_global_rect()]
			)


## The level banner spaces out the letters of the font it shares with the inventory.
func test_no_other_screen_spaces_out_its_letters() -> void:
	for words: Control in _panel.find_children("*", "Control", true, false):
		var font: FontVariation = words.get_theme_font(&"font") as FontVariation

		if font != null and (words is Label or words is Button or words is LineEdit):
			assert_eq(font.spacing_glyph, 0, words.get(&"text"))


func _open_in(window: Vector2i) -> void:
	_panel.set_open(false)
	_screen.size = window
	_panel.set_open(true)
	# The time the panel takes to grow into place.
	await wait_seconds(0.4)


func _check_words(window: Vector2i) -> void:
	var frame: Rect2 = _frame().get_global_rect().grow(SLACK)

	for part: Control in _panel.find_children("*", "Control", true, false):
		var room: Rect2 = part.get_global_rect()
		var words: Vector2

		if (
			not (part is Label or part is Button or part is LineEdit)
			or not part.is_visible_in_tree()
		):
			continue

		words = _words_size(part) * part.get_global_transform().get_scale()

		assert_true(
			words.x <= room.size.x + SLACK and words.y <= room.size.y + SLACK,
			'%s: "%s" needs %s and has %s' % [window, part.get(&"text"), words, room.size]
		)
		assert_true(
			room.position.x >= frame.position.x and room.end.x <= frame.end.x,
			'%s: "%s" leaves the panel by the side' % [window, part.get(&"text")]
		)

		if _scroll_over(part) == null:
			assert_true(
				frame.encloses(room),
				'%s: "%s" leaves the panel: %s of %s' % [window, part.get(&"text"), room, frame]
			)


## What the words measure with their own font, broken in lines where the part breaks them.
func _words_size(part: Control) -> Vector2:
	var font: Font = part.get_theme_font(&"font")
	var size: int = part.get_theme_font_size(&"font_size")
	var style: StyleBox = part.get_theme_stylebox(&"normal")
	var margin: Vector2 = style.get_minimum_size() if style != null else Vector2.ZERO
	var breaks: bool = part.get(&"autowrap_mode") not in [null, TextServer.AUTOWRAP_OFF]

	if breaks:
		return (
			font.get_multiline_string_size(
				part.get(&"text"), HORIZONTAL_ALIGNMENT_LEFT, part.size.x - margin.x, size
			)
			+ margin
		)

	return font.get_string_size(part.get(&"text"), HORIZONTAL_ALIGNMENT_LEFT, -1, size) + margin


func _frame() -> Control:
	var parts: Array[Node] = _panel.find_children("*", "Control", true, false)

	return parts.filter(func(p: Node) -> bool: return p is Panel or p is PanelContainer)[0]


func _scroll_over(part: Control) -> ScrollContainer:
	var over: Node = part.get_parent()

	while over != null and not over is ScrollContainer:
		over = over.get_parent()

	return over as ScrollContainer
