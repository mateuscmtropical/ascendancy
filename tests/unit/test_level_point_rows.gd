extends GutTest
## O plano dos pontos no quadro de nível (LevelPointRows; o dono, 15/12): cada ponto vai onde o
## jogador quiser, Shift e Backspace tiram, fechar sem confirmar devolve, e cada linha tem uma
## barrinha com o nível e os pontos planejados.

var _combat: PlayerCombat
var _vitals: Vitals
var _notice: LevelUpNotice


func before_each() -> void:
	_combat = PlayerCombat.new()
	_vitals = Vitals.new()
	_vitals.max_by_pool = PlayerCombat.MAX_BY_POOL.duplicate()
	_combat.vitals = _vitals
	add_child_autofree(_vitals)
	_notice = LevelUpNotice.new()
	_notice.combat = _combat
	_notice.vitals = _vitals
	add_child_autofree(_notice)


func after_each() -> void:
	_combat.free()


func test_closing_without_confirming_gives_the_planned_points_back() -> void:
	_level_up()
	_notice.set_open(true)
	_press_key(KEY_1)
	_notice.set_open(false)

	assert_eq(_combat.unspent_points, 1)
	assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), 200.0)
	assert_eq(_notice.point_rows().planned_total(), 0, "the plan is gone")
	assert_true(_notice.is_badge_shown(), "the point still waits")


func test_several_levels_spread_their_points_on_different_attributes() -> void:
	_level_up()
	_level_up()
	_level_up()
	_notice.set_open(true)
	_press_key(KEY_1)
	_press_key(KEY_4)
	_press_key(KEY_5)
	_press_key(KEY_ENTER)

	assert_eq(_combat.unspent_points, 0)
	assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), 216.0)
	assert_eq(_combat.attributes.level_of(HeroAttributes.Stat.STRENGTH), 11)
	assert_eq(_combat.attributes.level_of(HeroAttributes.Stat.INTELLIGENCE), 11)
	assert_eq(_combat.attributes.level_of(HeroAttributes.Stat.MANA), 10, "untouched")


func test_shift_and_backspace_take_planned_points_back() -> void:
	var rows: LevelPointRows

	_level_up()
	_level_up()
	_notice.set_open(true)
	rows = _notice.point_rows()
	_press_key(KEY_4)
	_press_key(KEY_4)
	_press_key(KEY_4, true)

	assert_eq(rows.planned(HeroAttributes.Stat.STRENGTH), 1, "Shift + 4 took one back")

	_press_key(KEY_BACKSPACE)

	assert_eq(rows.planned_total(), 0, "Backspace undid the plan")
	assert_eq(_combat.unspent_points, 2, "nothing was spent")


func test_each_row_has_a_bar_with_the_level_and_the_planned_points() -> void:
	var rows: LevelPointRows
	var top: float = HeroAttributes.MAX_LEVEL

	_level_up()
	_level_up()
	_notice.set_open(true)
	rows = _notice.point_rows()
	_press_key(KEY_4)
	_press_key(KEY_4)

	assert_eq(rows.bar_shares(HeroAttributes.Stat.STRENGTH), Vector2(10.0 / top, 12.0 / top))
	assert_eq(rows.bar_shares(HeroAttributes.Stat.HEALTH), Vector2(10.0 / top, 10.0 / top))
	assert_eq(rows.row_text(HeroAttributes.Stat.STRENGTH), "Strength  10 → 12  +10% damage")
	assert_eq(rows.row_text(HeroAttributes.Stat.HEALTH), "Health  10  200")
	assert_eq(
		rows.row_text(HeroAttributes.Stat.INTELLIGENCE),
		"Intelligence  10  +0% damage\nFireball II at 13"
	)


func test_the_label_fits_the_plan_up_to_the_top() -> void:
	var stat: HeroAttributes.Stat = HeroAttributes.Stat.STRENGTH
	var label: Label = _notice.point_rows()._levels[stat]
	var font: Font = label.get_theme_font(&"font")
	var font_size: int = label.get_theme_font_size(&"font_size")
	var width: float = font.get_string_size("99 → 100", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x

	assert_lte(width, LevelPointRows.LEVEL_WIDTH)


func test_the_banner_title_does_not_space_every_level_label() -> void:
	var row: Label = _notice.point_rows()._levels[HeroAttributes.Stat.STRENGTH]
	var row_font: FontVariation = row.get_theme_font(&"font") as FontVariation
	var title: Label
	var title_font: FontVariation

	for child in _notice._banner.get_children():
		if child is Label and child.text == "LEVEL UP":
			title = child
			break

	assert_not_null(title, "the banner keeps its title")

	if title == null:
		return

	title_font = title.get_theme_font(&"font") as FontVariation

	assert_ne(title_font, row_font, "only the title owns its letter spacing")
	assert_eq(title_font.spacing_glyph, 8)
	assert_eq(row_font.spacing_glyph, 0)
	assert_eq(InventoryStyle.font(900).spacing_glyph, 0)


## The spell that opens next was cut off by the column once the damage came in front of it.
func test_what_intelligence_does_fits_its_column_at_every_level() -> void:
	var stat: HeroAttributes.Stat = HeroAttributes.Stat.INTELLIGENCE
	var rows: LevelPointRows = _notice.point_rows()
	var label: Label = rows._details[stat]
	var font: Font = label.get_theme_font(&"font")
	var font_size: int = label.get_theme_font_size(&"font_size")

	for level in range(HeroAttributes.START_LEVEL, HeroAttributes.MAX_LEVEL + 1):
		var size: Vector2 = font.get_multiline_string_size(
			rows._effect(stat, level, 0), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
		)

		assert_lte(size.x, LevelPointRows.DETAIL_WIDTH, "level %d" % level)
		assert_lte(size.y - 4.0, LevelPointRows.ROW_HEIGHT, "level %d" % level)


func test_without_points_the_number_keys_stay_with_the_game() -> void:
	var press: InputEventKey = InputEventKey.new()

	_notice.set_open(true)
	press.physical_keycode = KEY_1
	press.pressed = true
	get_viewport().push_input(press)

	assert_false(get_viewport().is_input_handled(), "1 still swaps the weapon")


func test_a_click_beside_the_open_panel_does_not_reach_the_game() -> void:
	_level_up()
	_notice.set_open(true)

	assert_true(_notice._blocker.visible, "the whole window catches the click")
	assert_eq(_notice._blocker.mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "the mouse is free for the buttons")


func _press_key(key: Key, with_shift: bool = false) -> void:
	var press: InputEventKey = InputEventKey.new()

	press.physical_keycode = key
	press.shift_pressed = with_shift
	press.pressed = true
	_notice._input(press)


func _level_up() -> void:
	_combat.unspent_points += PlayerCombat.POINTS_PER_LEVEL
	_combat.level += 1
	_combat.leveled_up.emit(_combat.level)
