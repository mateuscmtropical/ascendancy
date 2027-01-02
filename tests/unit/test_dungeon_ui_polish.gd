extends GutTest
## Regression tests for Item 7 UI & text polish across menus, banners, dials, and panels.

const SETTINGS_SCENE: PackedScene = preload("res://features/ui/settings_menu.tscn")
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")


func after_each() -> void:
	get_tree().paused = false


func test_settings_menu_layer_scroll_and_720p_fit() -> void:
	var menu: SettingsMenu = SETTINGS_SCENE.instantiate()
	var panel: PanelContainer
	var window: Window = get_window()
	var old_size: Vector2i = window.size

	add_child_autofree(menu)
	panel = menu.get_node(^"Panel") as PanelContainer

	assert_eq(menu.layer, 25, "above InventoryScreen and AdminPanel at layer 20")
	assert_eq(
		GameSettings.LABEL_BY_SETTING[GameSettings.Setting.SCREEN_SPACE_AA],
		"Anti-aliasing (FXAA/SMAA)"
	)

	for row_name: String in ["%DisplayRows", "%GraphicsRows", "%AudioRows"]:
		var scroll: ScrollContainer = menu.get_node(row_name).get_parent() as ScrollContainer

		assert_not_null(scroll, "%s wrapped in ScrollContainer" % row_name)
		assert_eq(scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED)

	window.size = Vector2i(1280, 720)
	menu.show()
	menu._fit()
	await wait_process_frames(2)

	var screen: Vector2 = menu.get_viewport().get_visible_rect().size

	assert_lte(panel.size.y, screen.y * SettingsMenu.PANEL_MAX_HEIGHT_SHARE + 0.5)
	assert_gte(panel.position.y, 0.0, "title never clips above viewport")
	assert_lte(panel.position.y + panel.size.y, screen.y + 0.5, "buttons never clip below")
	window.size = old_size


func test_modal_input_guard_blocks_inventory_and_level_up() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var menu: SettingsMenu = SETTINGS_SCENE.instantiate()
	var bag: InventoryScreen
	var notice: LevelUpNotice

	add_child_autofree(player)
	add_child_autofree(menu)
	bag = player.get_node(^"InventoryScreen") as InventoryScreen
	notice = player.get_node(^"LevelUpNotice") as LevelUpNotice
	await wait_physics_frames(2)

	menu.show()
	_press(InventoryScreen.TOGGLE_ACTION)
	_press(LevelUpNotice.TOGGLE_ACTION)
	assert_false(bag.visible, "E blocked while SettingsMenu is open")
	assert_false(notice.is_open(), "L blocked while SettingsMenu is open")

	menu.hide()
	player.is_input_enabled = false
	_press(InventoryScreen.TOGGLE_ACTION)
	_press(LevelUpNotice.TOGGLE_ACTION)
	assert_false(bag.visible, "E blocked when player input is disabled")
	assert_false(notice.is_open(), "L blocked when player input is disabled")

	player.is_input_enabled = true
	_press(LevelUpNotice.TOGGLE_ACTION)
	assert_true(notice.is_open(), "L opens normally when unblocked")
	_press(InventoryScreen.TOGGLE_ACTION)
	assert_false(bag.visible, "E blocked while LevelUpNotice holds mouse")
	notice.set_open(false)
	_press(InventoryScreen.TOGGLE_ACTION)
	assert_true(bag.visible, "E opens normally once modal closes")
	bag.set_open(false)


func test_boss_bar_layer_and_narrow_width_clamp() -> void:
	var bar: BossBar = BossBar.new()

	add_child_autofree(bar)
	assert_eq(bar.layer, 6, "above LootToast at layer 5")
	assert_almost_eq(BossBar.bar_width_for(Vector2(1920.0, 1080.0)), BossBar.WIDTH, 0.01)
	assert_lte(BossBar.bar_width_for(Vector2(1024.0, 768.0)), 1024.0 * 0.62 + 0.01)
	assert_lte(BossBar.bar_width_for(Vector2(800.0, 600.0)), 800.0 * 0.62 + 0.01)


func test_level_up_banner_defers_while_boss_banner_is_visible() -> void:
	var boss_banner: BossBanner = BossBanner.new()
	var combat: PlayerCombat = PlayerCombat.new()
	var vitals: Vitals = Vitals.new()
	var notice: LevelUpNotice = LevelUpNotice.new()

	vitals.max_by_pool = PlayerCombat.MAX_BY_POOL.duplicate()
	combat.vitals = vitals
	notice.combat = combat
	notice.vitals = vitals
	add_child_autofree(boss_banner)
	add_child_autofree(vitals)
	add_child_autofree(notice)

	assert_true(boss_banner.is_in_group(BossBanner.GROUP))
	boss_banner.open()
	combat.unspent_points += 1
	combat.level += 1
	combat.leveled_up.emit(combat.level)

	assert_false(notice.is_banner_shown(), "LEVEL UP deferred behind VANQUISHED")
	assert_true(notice._banner.is_deferred())

	boss_banner.hide()
	await wait_process_frames(2)

	assert_true(notice.is_banner_shown(), "LEVEL UP appears once VANQUISHED ends")
	assert_eq(notice.banner_text(), "Level 2")

	boss_banner.open()
	await wait_process_frames(2)

	assert_false(notice.is_banner_shown(), "active LEVEL UP yields if VANQUISHED opens")
	assert_true(notice._banner.is_deferred())

	boss_banner.hide()
	await wait_process_frames(2)

	assert_true(notice.is_banner_shown(), "LEVEL UP resumes after VANQUISHED hides")
	combat.free()


func test_radial_dial_scales_and_bounds_slices_within_ring() -> void:
	var host: Control = Control.new()
	var dial: RadialDial = RadialDial.new()
	var icon: ImageTexture = ImageTexture.create_from_image(
		Image.create(16, 16, false, Image.FORMAT_RGBA8)
	)

	host.size = Vector2(1280.0, 720.0)
	add_child_autofree(host)
	host.add_child(dial)
	assert_almost_eq(dial.scale_factor(), 720.0 / 1080.0, 0.001)

	for count: int in [4, 8]:
		var names: PackedStringArray = []
		var notes: PackedStringArray = []
		var colors: PackedColorArray = []
		var icons: Array[Texture2D] = []

		for index in count:
			names.append("Roasted Boar Meat")
			notes.append("x5")
			colors.append(Color.RED)
			icons.append(icon)

		dial.names = names
		dial.notes = notes
		dial.colors = colors
		dial.icons = icons
		dial.icon_scale = QuickUseWheel.CROWDED_ICON_SCALE if count >= 6 else 1.0
		dial.label_size = QuickUseWheel.CROWDED_LABEL_SIZE if count >= 6 else 20

		for is_lit: bool in [false, true]:
			var reach: float = RadialDial.DIAL_RADIUS * (1.08 if is_lit else 1.0)
			var top_rect: Rect2 = dial.slice_content_rect(0, is_lit)
			var bot_rect: Rect2 = dial.slice_content_rect(count / 2, is_lit)

			assert_lte(top_rect.end.y, -RadialDial.DIAL_HOLE, "top slice clears hole")
			assert_gte(top_rect.position.y, -reach, "top slice inside outer ring")
			assert_gte(bot_rect.position.y, RadialDial.DIAL_HOLE, "bottom slice clears hole")
			assert_lte(bot_rect.end.y, reach, "bottom slice inside outer ring")


func test_level_up_notice_footer_fits_panel_and_badge_tooltip_updates() -> void:
	var combat: PlayerCombat = PlayerCombat.new()
	var vitals: Vitals = Vitals.new()
	var notice: LevelUpNotice = LevelUpNotice.new()

	vitals.max_by_pool = PlayerCombat.MAX_BY_POOL.duplicate()
	combat.vitals = vitals
	notice.combat = combat
	notice.vitals = vitals
	add_child_autofree(vitals)
	add_child_autofree(notice)

	combat.unspent_points = 1
	combat.level = 2
	combat.leveled_up.emit(2)
	notice.set_open(true)
	await wait_process_frames(1)

	var footer_row: HBoxContainer = notice._footer.get_child(0) as HBoxContainer
	var footer_text: String = notice.footer_text()

	assert_lte(footer_row.get_combined_minimum_size().x, notice._footer.size.x)
	assert_lte(
		notice.point_rows().get_combined_minimum_size().x,
		LevelUpNotice.PANEL_SIZE.x - LevelUpNotice.PANEL_SIDE * 2.0 + 0.5
	)
	assert_string_contains(footer_text, "1 to spend:")
	assert_string_contains(footer_text, "Add")
	assert_string_contains(footer_text, "Remove")
	assert_string_contains(footer_text, "Close")

	notice.set_open(false)
	assert_eq(notice._badge.tooltip_text, "1 unspent point")

	combat.unspent_points = 2
	notice.forget_levels()
	assert_eq(notice._badge.tooltip_text, "2 unspent points")
	combat.free()


func test_inventory_detail_five_stat_compare_clears_equip_button() -> void:
	var detail: InventoryDetail = InventoryDetail.new()
	var lines: Array[Array] = [
		["Defense  10  »  20", 1],
		["Health  0  »  30", 1],
		["Stamina  0  »  20", 1],
		["Mana  0  »  10", 1],
		["Weight  4.0  »  3.0", 1],
	]

	add_child_autofree(detail)
	detail.show_item(&"espada_longa", 1, null, null, false)
	detail.show_compare(lines, "Padded Gambeson")
	await wait_process_frames(1)

	var compare_height: float = detail._compare.get_combined_minimum_size().y
	var compare_bottom: float = detail._compare.position.y + compare_height

	assert_lte(compare_bottom, detail._equip.position.y, "5-stat compare clears Equip button")
	assert_lt(detail._stats.position.x + detail._stats.size.x, detail._picture.position.x)
	assert_true(detail._name.clip_text)
	assert_gt(detail._name.size.x, 0.0)
	assert_eq(InventoryDetail.HAND_FONT_SIZE, 21)


func test_p2_polish_screens_stone_spell_dial_and_catalog() -> void:
	var stone: CarvedStone = CarvedStone.new("Words", 1.5)
	var defeat: DefeatScreen = DefeatScreen.new()
	var place_title: PlaceTitle = PlaceTitle.new()
	var loading: LoadingScreen = LoadingScreen.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var quick_wheel: QuickUseWheel

	add_child_autofree(stone)
	add_child_autofree(defeat)
	add_child_autofree(place_title)
	add_child_autofree(loading)
	add_child_autofree(player)
	quick_wheel = player.get_node(^"QuickUseWheel") as QuickUseWheel

	assert_true(stone.words.no_depth_test, "CarvedStone readable through foreground")
	assert_eq(defeat._woke.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	assert_gt(defeat._woke.position.x, 0.0)
	assert_eq(place_title._waiting_words.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	assert_gt(place_title._waiting_words.get_theme_constant(&"outline_size"), 0)
	assert_eq(loading._tip.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	assert_gt(quick_wheel._empty.get_theme_constant(&"outline_size"), 0)
	assert_eq(SpellDial.cast_hint(player.get_node(^"CleaveSpell")), "Click to draw")
	assert_eq(SpellDial.cast_hint(player.get_node(^"EclipseSpell")), "Black flame sword")
	assert_eq(SpellDial.cast_hint(player.get_node(^"FireballSpell")), "Hold to charge")
	assert_string_contains(ItemCatalog.info(&"espada_longa")["text"], "crossguard")
	assert_false(ItemCatalog.info(&"espada_longa")["text"].contains("cross guard"))


func _press(action: StringName) -> void:
	var press: InputEventAction = InputEventAction.new()

	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	press = press.duplicate()
	press.pressed = false
	Input.parse_input_event(press)
	Input.flush_buffered_events()
